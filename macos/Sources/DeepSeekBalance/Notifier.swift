import Foundation
import UserNotifications

/// Thin wrapper around `UNUserNotificationCenter`: permission queries and the low-balance alert.
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    static let shared = Notifier()

    private override init() {
        super.init()
    }

    func configure() {
        UNUserNotificationCenter.current().delegate = self
    }

    func authorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    @discardableResult
    func requestAuthorization() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        } catch {
            return false
        }
    }

    /// SPEC §8: title "DeepSeek balance low", body "Balance $12.43 is below your $15.00 alert."
    func postLowBalance(balance: Decimal, threshold: Decimal) {
        let content = UNMutableNotificationContent()
        content.title = "DeepSeek balance low"
        content.body = "Balance \(Money.usd(balance)) is below your \(Money.usd(threshold)) alert."
        content.sound = .default
        let request = UNNotificationRequest(
            identifier: "low-balance-\(UUID().uuidString)",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }

    /// Show the banner and play the sound even while the popover/app is active.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }
}
