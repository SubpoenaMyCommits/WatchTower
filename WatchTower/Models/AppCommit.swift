import Foundation

struct AppCommit: Identifiable, Hashable, Sendable {
    let id: Int64
    let repoID: Int64
    var sha: String
    var message: String
    var author: String
    var committedAt: String     // ISO 8601, UTC
    var htmlURL: String

    var repoFullName: String = ""   // joined from Repository, populated on load

    var shortSHA: String { String(sha.prefix(8)) }

    var title: String {
        message.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: true)
            .first.map(String.init) ?? message
    }

    var committedDate: Date? { ISODate.parse(committedAt) }
}
