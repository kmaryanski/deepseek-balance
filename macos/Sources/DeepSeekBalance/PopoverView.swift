import SwiftUI

extension View {
    /// Smooth numeric roll on macOS 14+; a no-op on macOS 13.
    @ViewBuilder
    func numericTransition(_ value: Double) -> some View {
        if #available(macOS 14.0, *) {
            self.contentTransition(.numericText(value: value))
        } else {
            self
        }
    }
}

struct PopoverView: View {
    @ObservedObject var state: AppState
    @FocusState private var apiKeyFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if state.hasKey {
                hero
                    .padding(.top, 14)
                Divider()
                    .opacity(0.45)
                    .padding(.top, 14)
                if state.isEditingAPIKey {
                    apiKeyEditor
                        .padding(.top, 12)
                } else {
                    settingsSection
                        .padding(.top, 12)
                    footer
                        .padding(.top, 12)
                }
            } else {
                onboarding
                    .padding(.top, 8)
                footer
                    .padding(.top, 14)
            }
        }
        .padding(16)
        .frame(width: Theme.width)
        .onAppear {
            // Put the cursor in the API key field on first run once the popover window is key.
            guard !state.hasKey else { return }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 150_000_000)
                if !state.hasKey { apiKeyFocused = true }
            }
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 8) {
            if let brand = IconAssets.brandChip {
                Image(nsImage: brand)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 24, height: 24)
                    .accessibilityLabel("DeepSeek API Balance icon")
            } else {
                Image(systemName: "dollarsign.circle.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 24, height: 24)
                    .accessibilityLabel("DeepSeek API Balance icon")
            }
            Text("DeepSeek API Balance")
                .font(.system(size: 13, weight: .semibold))
            Text(versionString)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.tertiary)
            Spacer()
            if state.hasKey {
                if state.isRefreshing {
                    ProgressView()
                        .controlSize(.small)
                        .frame(width: 22, height: 22)
                        .accessibilityLabel("Refreshing balance")
                } else {
                    Button {
                        state.refresh()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 12, weight: .semibold))
                            .frame(width: 22, height: 22)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
                    .help("Refresh now")
                    .accessibilityLabel("Refresh balance")
                }
            }
        }
    }

    // MARK: Balance

    @ViewBuilder
    private var hero: some View {
        if let balance = state.balance, !state.isUnavailable {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .center, spacing: 10) {
                    amountRow(balance.total, tint: state.isBelow ? Theme.danger : nil)
                        .opacity(state.isStale ? 0.5 : 1)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Topped-up \(Money.usd(balance.toppedUp))")
                        Text("Granted \(Money.usd(balance.granted))")
                        if state.lastError == nil, let updated = state.lastUpdated {
                            Text("Updated \(Money.relative(updated))")
                                .help(updated.formatted(date: .abbreviated, time: .shortened))
                        }
                    }
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: 0)
                }
                statusPill
                if let error = state.lastError {
                    Banner(icon: "wifi.exclamationmark", text: error, actionTitle: "Retry") {
                        state.refresh()
                    }
                }
            }
        } else if state.isUnavailable {
            VStack(alignment: .leading, spacing: 8) {
                amountRow(nil, tint: nil)
                statusPill
                Text("DeepSeek reports no USD balance for this account.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
        } else if state.isRefreshing || state.lastError == nil {
            VStack(alignment: .leading, spacing: 8) {
                skeletonRow
                statusPill
            }
        } else {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "wifi.exclamationmark")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.warning)
                    Text("Couldn't load balance")
                        .font(.system(size: 14, weight: .semibold))
                }
                Text(state.lastError ?? "")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Try Again") {
                    state.refresh()
                }
                .buttonStyle(SoftButtonStyle(prominent: true))
                .padding(.top, 2)
            }
        }
    }

    @ViewBuilder
    private func amountRow(_ amount: Decimal?, tint: Color?) -> some View {
        if let amount {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text("$")
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
                Text(Money.amount(amount))
                    .font(.system(size: 44, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(tint ?? Color.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .numericTransition(Money.doubleValue(amount))
                    .animation(.easeOut(duration: 0.25), value: amount)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Balance \(Money.usd(amount))")
        } else {
            Text("—")
                .font(.system(size: 44, weight: .semibold, design: .rounded))
                .foregroundStyle(.tertiary)
                .accessibilityLabel("No balance")
        }
    }

    private var skeletonRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text("$")
                .font(.system(size: 22, weight: .semibold, design: .rounded))
                .foregroundStyle(.tertiary)
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.primary.opacity(0.08))
                .frame(width: 118, height: 36)
        }
        .accessibilityLabel("Loading balance")
    }

    @ViewBuilder
    private var statusPill: some View {
        if state.isUnavailable {
            StatusPill(text: "No USD balance", color: .secondary)
        } else if state.lastError != nil, state.balance != nil {
            StatusPill(text: "Offline — showing last known", color: .secondary)
        } else if state.balance == nil {
            StatusPill(text: "Checking…", color: .secondary)
        } else if state.isBelow {
            StatusPill(text: "Below your \(Money.usd(state.config.thresholdUSD)) alert", color: Theme.danger)
        } else {
            StatusPill(text: "Above your \(Money.usd(state.config.thresholdUSD)) alert", color: Theme.positive)
        }
    }

    // MARK: Settings

    private var settingsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SettingRow(icon: "target", title: "Alert below") {
                HStack(spacing: 0) {
                    Text("$")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                    TextField("10.00", text: Binding(
                        get: { state.thresholdText },
                        set: { state.setThresholdText($0) }
                    ))
                    .textFieldStyle(.plain)
                    .font(.system(size: 13, weight: .medium))
                    .monospacedDigit()
                    .multilineTextAlignment(.trailing)
                    .frame(width: 44)
                    .help("Alert when the USD balance drops below this amount")
                    .accessibilityLabel("Alert threshold in US dollars")
                    Rectangle()
                        .fill(Color.primary.opacity(0.12))
                        .frame(width: 1, height: 16)
                        .padding(.horizontal, 4)
                    Button {
                        state.adjustThreshold(by: -1)
                    } label: {
                        Image(systemName: "minus")
                            .font(.system(size: 10, weight: .semibold))
                            .frame(width: 22, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help("Decrease alert amount by $1")
                    .accessibilityLabel("Decrease alert amount")
                    Button {
                        state.adjustThreshold(by: 1)
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 10, weight: .semibold))
                            .frame(width: 22, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help("Increase alert amount by $1")
                    .accessibilityLabel("Increase alert amount")
                }
                .padding(.leading, 8)
                .frame(height: Theme.fieldHeight)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(Color.primary.opacity(0.06))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(state.thresholdIsValid ? .clear : Theme.danger.opacity(0.85), lineWidth: 1)
                )
            }
            if !state.thresholdIsValid {
                errorLine("Enter a valid amount, for example 10 or 10.00.")
            }

            SettingRow(icon: "clock", title: "Refresh every") {
                HStack(spacing: 0) {
                    Text("min")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .fixedSize()
                    TextField("30", text: Binding(
                        get: { state.refreshMinutesText },
                        set: { state.setRefreshMinutesText($0) }
                    ))
                    .textFieldStyle(.plain)
                    .font(.system(size: 13, weight: .medium))
                    .monospacedDigit()
                    .multilineTextAlignment(.trailing)
                    .frame(width: 44)
                    .help("Minutes between automatic balance refreshes (1–1440)")
                    .accessibilityLabel("Refresh interval in minutes")
                    Rectangle()
                        .fill(Color.primary.opacity(0.12))
                        .frame(width: 1, height: 16)
                        .padding(.horizontal, 4)
                    Button {
                        state.adjustRefreshMinutes(by: -1)
                    } label: {
                        Image(systemName: "minus")
                            .font(.system(size: 10, weight: .semibold))
                            .frame(width: 22, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help("Decrease refresh interval by 1 minute")
                    .accessibilityLabel("Decrease refresh interval")
                    Button {
                        state.adjustRefreshMinutes(by: 1)
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 10, weight: .semibold))
                            .frame(width: 22, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help("Increase refresh interval by 1 minute")
                    .accessibilityLabel("Increase refresh interval")
                }
                .padding(.leading, 8)
                .frame(height: Theme.fieldHeight)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(Color.primary.opacity(0.06))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(state.refreshMinutesIsValid ? .clear : Theme.danger.opacity(0.85), lineWidth: 1)
                )
                .fixedSize(horizontal: true, vertical: false)
            }
            if !state.refreshMinutesIsValid {
                errorLine("Enter whole minutes between 1 and 1440.")
            }

            SettingRow(icon: "bell", title: "Notifications") {
                Toggle("", isOn: Binding(
                    get: { state.config.notificationsEnabled },
                    set: { state.setNotificationsEnabled($0) }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .accessibilityLabel("Low balance notifications")
            }
            if state.config.notificationsEnabled, state.notificationPermission == .denied {
                deniedHint
            }

            SettingRow(icon: "power", title: "Open at Login") {
                Toggle("", isOn: Binding(
                    get: { state.launchAtLogin },
                    set: { state.setLaunchAtLogin($0) }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .accessibilityLabel("Open at Login")
            }
            if let error = state.launchAtLoginError {
                errorLine(error)
            }

            if let error = state.persistError {
                errorLine(error)
            }
        }
    }

    /// Shown in place of the settings rows while the user is replacing the API key.
    private var apiKeyEditor: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                GlyphTile(systemName: "key.fill")
                Text("Change API key")
                    .font(.system(size: 13))
                Spacer()
            }
            HStack(spacing: 6) {
                SecureField("sk-…", text: $state.apiKeyDraft)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13, design: .monospaced))
                    .fieldBackground()
                    .focused($apiKeyFocused)
                    .onSubmit { saveAndCloseAPIKey() }
                    .accessibilityLabel("New DeepSeek API key")
                Button("Save") {
                    saveAndCloseAPIKey()
                }
                .buttonStyle(SoftButtonStyle(prominent: true))
                .disabled(!state.canSaveAPIKey)
                .opacity(state.canSaveAPIKey ? 1 : 0.45)
                Button("Cancel") {
                    cancelEditingAPIKey()
                }
                .buttonStyle(SoftButtonStyle())
            }
            .padding(.leading, Theme.tileSize + 8)
            Text("Saving a different key reloads the balance for that account.")
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, Theme.tileSize + 8)
        }
    }

    private func beginEditingAPIKey() {
        state.apiKeyDraft = state.config.apiKey
        state.isEditingAPIKey = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 100_000_000)
            apiKeyFocused = true
        }
    }

    private func saveAndCloseAPIKey() {
        state.saveAPIKey()
        apiKeyFocused = false
    }

    private func cancelEditingAPIKey() {
        state.cancelEditingAPIKey()
        apiKeyFocused = false
    }

    private var deniedHint: some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(Theme.warning)
            Text("Notifications are blocked in System Settings.")
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 2)
            Button("Open") {
                state.openNotificationSettings()
            }
            .buttonStyle(.link)
            .font(.system(size: 10.5, weight: .medium))
        }
        .padding(.leading, Theme.tileSize + 8)
    }

    private func errorLine(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10.5))
            .foregroundStyle(Theme.danger)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.leading, Theme.tileSize + 8)
    }

    // MARK: Onboarding

    private var onboarding: some View {
        VStack(spacing: 12) {
            if let brand = IconAssets.brandChip {
                Image(nsImage: brand)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 56, height: 56)
                    .padding(.top, 8)
                    .accessibilityLabel("DeepSeek API Balance icon")
            }
            Text("Connect your DeepSeek account")
                .font(.system(size: 15, weight: .semibold))
            Text("Paste an API key to watch your USD balance. It's stored only in a local file on this Mac.")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                SecureField("sk-…", text: $state.apiKeyDraft)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13, design: .monospaced))
                    .fieldBackground()
                    .focused($apiKeyFocused)
                    .onSubmit { state.saveAPIKey() }
                    .accessibilityLabel("DeepSeek API key")
                Button("Save & Check") {
                    state.saveAPIKey()
                }
                .buttonStyle(SoftButtonStyle(prominent: true))
                .disabled(!state.canSaveAPIKey)
                .opacity(state.canSaveAPIKey ? 1 : 0.45)
            }
            .padding(.top, 2)
            if let error = state.lastError {
                Text(error)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.danger)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let error = state.persistError {
                Text(error)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.danger)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Footer

    private var footer: some View {
        HStack(spacing: 8) {
            if state.hasKey {
                Button {
                    beginEditingAPIKey()
                } label: {
                    Label("Change API Key", systemImage: "key.fill")
                }
                .buttonStyle(SoftButtonStyle())
                .help("Replace the stored DeepSeek API key")
                Spacer(minLength: 4)
            }
            Button {
                NSApp.terminate(nil)
            } label: {
                Label("Quit", systemImage: "power")
            }
            .buttonStyle(SoftButtonStyle())
            .keyboardShortcut("q", modifiers: .command)
            .help("Quit DeepSeek API Balance")
        }
    }

    private var versionString: String {
        guard let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String, !version.isEmpty else {
            return ""
        }
        return "v\(version)"
    }
}
