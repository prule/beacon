import Foundation
import UserNotifications

/// Posts a notification when a service transitions to DOWN.
///
/// Notification delivery needs a signed app bundle; when Beacon runs straight from
/// `swift run` the request quietly fails, so every call is defensive.
final class Notifier {

    private var requested = false

    /// Asks once. The answer is not stored: if the user declines, the system
    /// drops later notifications itself, so there is nothing to check here.
    func requestAuthorizationIfNeeded() {
        guard !requested, Bundle.main.bundleIdentifier != nil else { return }
        requested = true
        guard let center = center() else { return }
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    func serviceWentDown(name: String, environment: String, reason: String) {
        requestAuthorizationIfNeeded()
        guard let center = center() else { return }

        let content = UNMutableNotificationContent()
        content.title = "\(name) is DOWN"
        content.subtitle = environment
        content.body = reason
        content.sound = .default

        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        center.add(request, withCompletionHandler: nil)
    }

    /// `UNUserNotificationCenter.current()` traps when there is no bundle identifier.
    private func center() -> UNUserNotificationCenter? {
        guard Bundle.main.bundleIdentifier != nil else { return nil }
        return UNUserNotificationCenter.current()
    }
}
