import Foundation

actor GitLabService {
    static let shared = GitLabService()

    private static let apiBase = "https://gitlab.com/api/v4"

    private let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 15
        return URLSession(configuration: config)
    }()

    // MARK: - Read-only project queries (the token is optional and only needed for private projects)

    func fetchReleases(owner: String, repo: String, token: String?, perPage: Int = 30) async throws -> [GitLabRelease] {
        try await get("releases?per_page=\(perPage)", owner: owner, repo: repo, token: token)
    }

    func fetchCommits(owner: String, repo: String, token: String?, perPage: Int = 20) async throws -> [GitLabCommit] {
        try await get("repository/commits?per_page=\(perPage)", owner: owner, repo: repo, token: token)
    }

    func checkProject(owner: String, repo: String, token: String?) async -> RepositoryCheckResult {
        guard let request = request("", owner: owner, repo: repo, token: token) else { return .invalid }
        do {
            let (_, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else { return .unknown }
            switch http.statusCode {
            case 200:      return .accessible
            case 404:      return .notFound
            case 401, 403: return .forbidden
            default:       return .unknown
            }
        } catch {
            return .unknown
        }
    }

    // MARK: - Helpers

    private func request(_ suffix: String, owner: String, repo: String, token: String?) -> URLRequest? {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        guard let project = "\(owner)/\(repo)".addingPercentEncoding(withAllowedCharacters: allowed) else { return nil }
        let tail = suffix.isEmpty ? "" : "/\(suffix)"
        guard let url = URL(string: "\(Self.apiBase)/projects/\(project)\(tail)") else { return nil }
        var request = URLRequest(url: url)
        if let token, !token.isEmpty {
            request.setValue(token, forHTTPHeaderField: "PRIVATE-TOKEN")
        }
        return request
    }

    private func get<T: Decodable>(_ suffix: String, owner: String, repo: String, token: String?) async throws -> T {
        let path = "\(owner)/\(repo)"
        guard let request = request(suffix, owner: owner, repo: repo, token: token) else {
            throw GitLabError.notFound(path: path, hasToken: token != nil)
        }
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw GitLabError.badResponse }

        switch http.statusCode {
        case 200:
            return try JSONDecoder().decode(T.self, from: data)
        case 401:
            throw GitLabError.unauthorized
        case 403:
            throw GitLabError.forbidden(path: path)
        case 404:
            throw GitLabError.notFound(path: path, hasToken: token != nil)
        case 429:
            throw GitLabError.rateLimited
        default:
            throw GitLabError.apiError("HTTP \(http.statusCode)")
        }
    }
}

// MARK: - API models

struct GitLabRelease: Decodable {
    let tagName: String
    let name: String?
    let description: String?
    let releasedAt: String?
    let links: Links?

    struct Links: Decodable {
        let selfURL: String?
        enum CodingKeys: String, CodingKey {
            case selfURL = "self"
        }
    }

    enum CodingKeys: String, CodingKey {
        case tagName    = "tag_name"
        case name
        case description
        case releasedAt = "released_at"
        case links      = "_links"
    }
}

struct GitLabCommit: Decodable {
    let id: String
    let title: String?
    let message: String?
    let authorName: String?
    let committedDate: String?
    let webUrl: String?

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case message
        case authorName    = "author_name"
        case committedDate = "committed_date"
        case webUrl        = "web_url"
    }
}

enum GitLabError: LocalizedError {
    case badResponse
    case unauthorized
    case forbidden(path: String)
    case rateLimited
    case notFound(path: String, hasToken: Bool)
    case apiError(String)

    var errorDescription: String? {
        switch self {
        case .badResponse:
            return "Invalid response from GitLab."
        case .unauthorized:
            return "GitLab rejected the token. Check it in Settings."
        case .forbidden(let p):
            return "GitLab project \(p) does not allow this with the current token."
        case .rateLimited:
            return "GitLab rate limit hit. Try again shortly."
        case .notFound(let p, let hasToken):
            return hasToken
                ? "GitLab project \(p) not found, or the token cannot see it."
                : "GitLab project \(p) not found. Private projects need a token in Settings."
        case .apiError(let m):
            return "GitLab API error: \(m)"
        }
    }
}
