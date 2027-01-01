import AppKit
import Combine
import ServiceManagement
import UserNotifications
import DeepSeekBalanceCore

enum NotificationPermission: Equatable {
    case unknown
    case notDetermined
    case authorized
    case denied

    init(_ status: UNAuthorizationStatus) {
        switch status {
        case .authorized, .provisional, .ephemeral:
            self = .authorized
        case .denied:
            self = .denied
        case .notDetermined:
            self = .notDetermined
        @unknown default:
            self = .unknown
        }
    }
}

@MainActor
final class AppState: ObservableObject {
    // Balance
    @Published private(set) var balance: Balance?
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var lastError: String?
    @Published private(set) var isUnavailable = false
    @Published private(set) var isRefreshing = false
    @Published private(set) var isBelow = false

    // Settings
    @Published private(set) var config: Config
    @Published var thresholdText: String
    @Published var refreshMinutesText: String
    @Published var apiKeyDraft: String
    @Published private(set) var notificationPermission: NotificationPermission = .unknown
    @Published private(set) var launchAtLogin = false
    @Published private(set) var launchAtLoginError: String?
    @Published private(set) var persistError: String?
    /// True while the settings rows are swapped for the "Change API key" editor.
    @Published var isEditingAPIKey = false

    private let store: ConfigStore
    private let client: DeepSeekClient
    private let notifier: Notifier
    private var latch = AlertLatch()
    private var refreshTimer: DispatchSourceTimer?
    private var wakeObserver: NSObjectProtocol?
    private var refreshTask: Task<Void, Never>?
    private var isStarted = false

    init(
        store: ConfigStore = ConfigStore(),
        client: DeepSeekClient = DeepSeekClient(),
        notifier: Notifier = .shared
    ) {
        self.store = store
        self.client = client
        self.notifier = notifier
        let loaded = store.load() ?? .default
        self.config = loaded
        self.thresholdText = Self.plainString(loaded.thresholdUSD)
        self.refreshMinutesText = String(loaded.refreshMinutes)
        self.apiKeyDraft = loaded.apiKey
        self.launchAtLogin = SMAppService.mainApp.status == .enabled
        notifier.configure()
    }

    deinit {
        refreshTimer?.cancel()
        refreshTask?.cancel()
        if let wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
        }
    }

    // MARK: Derived state

    var hasKey: Bool {
        !config.apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// A previous balance exists but the latest attempt failed.
    var isStale: Bool {
        lastError != nil && balance != nil
    }

    var thresholdIsValid: Bool {
        Self.parseThreshold(thresholdText) != nil
    }

    var refreshMinutesIsValid: Bool {
        Self.parseRefreshMinutes(refreshMinutesText) != nil
    }

    var apiKeyIsDirty: Bool {
        apiKeyDraft.trimmingCharacters(in: .whitespacesAndNewlines) != config.apiKey
    }

    var canSaveAPIKey: Bool {
        let trimmed = apiKeyDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmed.isEmpty && trimmed != config.apiKey
    }

    // MARK: Lifecycle

    func start() {
        guard !isStarted else { return }
        isStarted = true

        // SPEC §3: every `refreshMinutes` minutes (default 30), with leeway so the OS can
        // coalesce the wake-up.
        rescheduleRefreshTimer()

        // Refresh on wake from sleep if the last successful fetch is older than a minute.
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                if let last = self.lastUpdated, Date().timeIntervalSince(last) < 60 { return }
                self.refresh()
            }
        }

        Task { await refreshNotificationPermission() }
        if hasKey { refresh() }
    }

    /// (Re)starts the periodic refresh timer for the current `refreshMinutes` setting.
    private func rescheduleRefreshTimer() {
        refreshTimer?.cancel()
        let interval = TimeInterval(config.refreshMinutes * 60)
        let leeway = min(180, max(1, Int(interval * 0.1)))
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now() + interval, repeating: interval, leeway: .seconds(leeway))
        timer.setEventHandler { [weak self] in
            Task { @MainActor in self?.refresh() }
        }
        timer.resume()
        refreshTimer = timer
    }

    // MARK: Balance

    func refresh() {
        guard hasKey, !isRefreshing else { return }
        isRefreshing = true
        let key = config.apiKey
        let client = self.client
        refreshTask = Task { [weak self] in
            let result: Result<FetchOutcome, DeepSeekError>
            do {
                result = .success(try await client.fetchBalance(apiKey: key))
            } catch let error as DeepSeekError {
                result = .failure(error)
            } catch {
                result = .failure(.network(error.localizedDescription))
            }
            guard let self, !Task.isCancelled else { return }
            switch result {
            case .success(let outcome): self.apply(outcome)
            case .failure(let error): self.apply(error)
            }
        }
    }

    private func apply(_ outcome: FetchOutcome) {
        isRefreshing = false
        switch outcome {
        case .ok(let newBalance):
            balance = newBalance
            isUnavailable = false
            lastError = nil
            lastUpdated = Date()
            evaluateAlert()
        case .unavailable:
            // Valid response, no USD entry: no alert, no icon change, last known balance kept.
            isUnavailable = true
            lastError = nil
        }
    }

    private func apply(_ error: DeepSeekError) {
        isRefreshing = false
        isUnavailable = false
        lastError = error.errorDescription ?? "Something went wrong."
    }

    // MARK: Alerting (SPEC §4)

    private func evaluateAlert() {
        let below: Bool
        if let balance {
            below = balance.total < config.thresholdUSD
        } else {
            below = false
        }
        if isBelow != below { isBelow = below }

        let wantsNotification = latch.shouldNotify(below: below, notificationsEnabled: config.notificationsEnabled)
        guard wantsNotification, let balance else { return }
        let threshold = config.thresholdUSD
        Task { await deliverAlert(balance: balance.total, threshold: threshold) }
    }

    private func deliverAlert(balance: Decimal, threshold: Decimal) async {
        var status = await notifier.authorizationStatus()
        if status == .notDetermined {
            _ = await notifier.requestAuthorization()
            status = await notifier.authorizationStatus()
        }
        notificationPermission = NotificationPermission(status)
        guard notificationPermission == .authorized else { return }
        // Re-check: the balance, threshold or toggle may have changed while awaiting permission.
        guard isBelow, config.notificationsEnabled, !latch.notifiedThisEpisode else { return }
        notifier.postLowBalance(balance: balance, threshold: threshold)
        latch.markNotified()
    }

    func refreshNotificationPermission() async {
        notificationPermission = NotificationPermission(await notifier.authorizationStatus())
    }

    func setNotificationsEnabled(_ enabled: Bool) {
        guard config.notificationsEnabled != enabled else { return }
        config.notificationsEnabled = enabled
        persist()
        guard enabled else { return }
        // Turning notifications on while already below the threshold alerts once (SPEC §4).
        Task {
            var status = await notifier.authorizationStatus()
            if status == .notDetermined {
                _ = await notifier.requestAuthorization()
                status = await notifier.authorizationStatus()
            }
            notificationPermission = NotificationPermission(status)
            if notificationPermission == .authorized {
                evaluateAlert()
            }
        }
    }

    // MARK: Settings

    func setThresholdText(_ text: String) {
        thresholdText = text
        guard let value = Self.parseThreshold(text), value != config.thresholdUSD else { return }
        config.thresholdUSD = value
        persist()
        evaluateAlert()
    }

    /// Steps the alert amount by a whole dollar from the −/+ buttons; never goes below $0.
    func adjustThreshold(by delta: Decimal) {
        let current = Self.parseThreshold(thresholdText) ?? config.thresholdUSD
        let updated = max(0, current + delta)
        setThresholdText(Self.plainString(updated))
    }

    func setRefreshMinutesText(_ text: String) {
        refreshMinutesText = text
        guard let value = Self.parseRefreshMinutes(text), value != config.refreshMinutes else { return }
        config.refreshMinutes = value
        persist()
        rescheduleRefreshTimer()
    }

    /// Steps the refresh interval by whole minutes from the −/+ buttons, clamped to 1…1440.
    func adjustRefreshMinutes(by delta: Int) {
        let current = Self.parseRefreshMinutes(refreshMinutesText) ?? config.refreshMinutes
        let updated = Config.clampedRefreshMinutes(current + delta)
        setRefreshMinutesText(String(updated))
    }

    func saveAPIKey() {
        let key = apiKeyDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return }
        apiKeyDraft = key
        isEditingAPIKey = false
        guard key != config.apiKey else { return }
        config.apiKey = key
        persist()
        // A different key/account: forget the previous balance, threshold state and latch.
        balance = nil
        lastUpdated = nil
        lastError = nil
        isUnavailable = false
        isBelow = false
        latch = AlertLatch()
        refresh()
    }

    /// Leaves the API key editor without changing the stored key or the draft.
    func cancelEditingAPIKey() {
        apiKeyDraft = config.apiKey
        isEditingAPIKey = false
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        launchAtLoginError = nil
        let service = SMAppService.mainApp
        do {
            if enabled {
                if service.status != .enabled { try service.register() }
            } else {
                if service.status != .notRegistered { try service.unregister() }
            }
        } catch {
            launchAtLoginError = "Couldn't update login item: \(error.localizedDescription)"
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    func openNotificationSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") else { return }
        NSWorkspace.shared.open(url)
    }

    private func persist() {
        do {
            try store.save(config)
            persistError = nil
        } catch {
            persistError = "Couldn't save settings: \(error.localizedDescription)"
        }
    }

    // MARK: Helpers

    /// Non-negative decimal, optionally prefixed with "$"; accepts "." or "," as decimal separator.
    static func parseThreshold(_ text: String) -> Decimal? {
        ThresholdParser.parse(text)
    }

    static func plainString(_ value: Decimal) -> String {
        NSDecimalNumber(decimal: value).stringValue
    }

    /// Whole minutes inside `Config.refreshMinutesRange`; anything else is invalid.
    static func parseRefreshMinutes(_ text: String) -> Int? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let value = Int(trimmed), Config.refreshMinutesRange.contains(value) else { return nil }
        return value
    }
}
