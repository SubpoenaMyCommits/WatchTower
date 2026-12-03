import Foundation

enum RepositoryHost: String, CaseIterable, Identifiable, Codable, Sendable {
    case github
    case gitlab

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .github: return "GitHub"
        case .gitlab: return "GitLab"
        }
    }

    var baseURL: String {
        switch self {
        case .github: return "https://github.com"
        case .gitlab: return "https://gitlab.com"
        }
    }
}

struct Repository: Identifiable, Hashable, Sendable {
    let id: Int64
    var host: RepositoryHost
    var owner: String
    var repo: String
    var workspace: Workspace
    var description: String
    let addedAt: Date
    var lastFetchedAt: Date?

    var fullName: String { "\(owner)/\(repo)" }
    var htmlURL: String { "\(host.baseURL)/\(owner)/\(repo)" }

    // Accepts a pasted web address such as https://gitlab.com/group/sub/project/-/releases
    static func parse(urlString: String) -> (host: RepositoryHost, owner: String, repo: String)? {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed), let hostName = url.host?.lowercased() else { return nil }

        let host: RepositoryHost
        switch hostName {
        case "github.com", "www.github.com": host = .github
        case "gitlab.com", "www.gitlab.com": host = .gitlab
        default: return nil
        }

        var parts = url.path.split(separator: "/").map(String.init)
        if let dash = parts.firstIndex(of: "-") { parts = Array(parts[..<dash]) }
        if host == .github { parts = Array(parts.prefix(2)) }
        guard parts.count >= 2, var repo = parts.last else { return nil }
        if repo.hasSuffix(".git") { repo = String(repo.dropLast(4)) }
        guard !repo.isEmpty else { return nil }
        return (host, parts.dropLast().joined(separator: "/"), repo)
    }
}
