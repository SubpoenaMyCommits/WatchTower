import Foundation
import UserNotifications

struct NewReleaseNotice: Sendable {
    let repo: String
    let tag: String
}

enum ReleaseNotifier {
    // The notification centre needs a real app bundle; it is absent in command line test runs.
    private static var isAvailable: Bool { Bundle.main.bundleIdentifier != nil }

    static func requestPermission() {
        guard isAvailable else { return }
        let center = UNUserNotificationCenter.current()
        center.delegate = ForegroundPresenter.shared
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    static func notify(_ notices: [NewReleaseNotice]) {
        guard isAvailable, let first = notices.first else { return }

        let content = UNMutableNotificationContent()
        if notices.count == 1 {
            content.title = "New release: \(first.tag)"
            content.body = first.repo
        } else {
            content.title = "\(notices.count) new releases"
            content.body = notices.prefix(4).map { "\($0.repo) \($0.tag)" }.joined(separator: "\n")
        }
        content.sound = .default

        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
}

// Lets banners show while WATCHTOWER is the front app.
final class ForegroundPresenter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = ForegroundPresenter()

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }
}
