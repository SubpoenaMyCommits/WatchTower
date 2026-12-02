import Foundation

struct Repository: Identifiable, Hashable, Sendable {
    let id: Int64
    var owner: String
    var repo: String
    var workspace: Workspace
    var description: String
    let addedAt: Date

    var fullName: String { "\(owner)/\(repo)" }
    var htmlURL: String { "https://github.com/\(owner)/\(repo)" }
    var apiReleasesURL: String { "https://api.github.com/repos/\(owner)/\(repo)/releases" }
}
