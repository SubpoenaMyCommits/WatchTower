import Foundation

struct AppRelease: Identifiable, Hashable, Sendable {
    let id: Int64
    let repoID: Int64
    var tagName: String
    var name: String
    var body: String
    var publishedAt: String     // ISO 8601 from GitHub
    var htmlURL: String
    var isPrerelease: Bool
    let fetchedAt: Date

    var repoFullName: String = ""   // joined from Repository, populated on load

    var publishedDate: Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: publishedAt) { return d }
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: publishedAt)
    }

    var age: String {
        guard let d = publishedDate else { return "unknown" }
        let days = Calendar.current.dateComponents([.day], from: d, to: Date()).day ?? 0
        switch days {
        case 0:  return "today"
        case 1:  return "1 day ago"
        default: return "\(days) days ago"
        }
    }
}
