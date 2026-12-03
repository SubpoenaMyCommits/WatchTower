import Foundation

actor GitHubService {
    static let shared = GitHubService()

    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.httpAdditionalHeaders = ["Accept": "application/vnd.github+json"]
        config.timeoutIntervalForRequest = 15
        return URLSession(configuration: config)
    }()

    // MARK: - Fetch releases for a repository (read-only, unauthenticated)

    func fetchReleases(owner: String, repo: String, perPage: Int = 30) async throws -> [GitHubRelease] {
        let url = URL(string: "https://api.github.com/repos/\(owner)/\(repo)/releases?per_page=\(perPage)")!
        let (data, response) = try await session.data(from: url)

        guard let http = response as? HTTPURLResponse else {
            throw GitHubError.badResponse
        }

        switch http.statusCode {
        case 200:
            return try JSONDecoder().decode([GitHubRelease].self, from: data)
        case 403, 429:
            throw GitHubError.rateLimited
        case 404:
            throw GitHubError.notFound(owner: owner, repo: repo)
        default:
            let msg = (try? JSONDecoder().decode(GitHubErrorResponse.self, from: data))?.message ?? "HTTP \(http.statusCode)"
            throw GitHubError.apiError(msg)
        }
    }

    // MARK: - Fetch recent commits on the default branch (read-only, unauthenticated)

    func fetchCommits(owner: String, repo: String, perPage: Int = 20) async throws -> [GitHubCommit] {
        let url = URL(string: "https://api.github.com/repos/\(owner)/\(repo)/commits?per_page=\(perPage)")!
        let (data, response) = try await session.data(from: url)

        guard let http = response as? HTTPURLResponse else {
            throw GitHubError.badResponse
        }

        switch http.statusCode {
        case 200:
            return try JSONDecoder().decode([GitHubCommit].self, from: data)
        case 409:
            return []   // empty repository
        case 403, 429:
            throw GitHubError.rateLimited
        case 404:
            throw GitHubError.notFound(owner: owner, repo: repo)
        default:
            let msg = (try? JSONDecoder().decode(GitHubErrorResponse.self, from: data))?.message ?? "HTTP \(http.statusCode)"
            throw GitHubError.apiError(msg)
        }
    }

    // MARK: - Verify repo is accessible (HEAD request)

    func checkRepository(owner: String, repo: String) async -> RepositoryCheckResult {
        guard let url = URL(string: "https://api.github.com/repos/\(owner)/\(repo)") else {
            return .invalid
        }
        var req = URLRequest(url: url)
        req.httpMethod = "HEAD"
        do {
            let (_, response) = try await session.data(for: req)
            guard let http = response as? HTTPURLResponse else { return .unknown }
            switch http.statusCode {
            case 200: return .accessible
            case 404: return .notFound
            case 403: return .forbidden
            default:  return .unknown
            }
        } catch {
            return .unknown
        }
    }
}

// MARK: - API models

struct GitHubRelease: Decodable {
    let tagName: String
    let name: String?
    let body: String?
    let publishedAt: String?
    let htmlUrl: String
    let prerelease: Bool

    enum CodingKeys: String, CodingKey {
        case tagName    = "tag_name"
        case name
        case body
        case publishedAt = "published_at"
        case htmlUrl    = "html_url"
        case prerelease
    }
}

struct GitHubCommit: Decodable {
    let sha: String
    let htmlUrl: String
    let commit: Detail

    struct Detail: Decodable {
        let message: String
        let author: Author?
    }

    struct Author: Decodable {
        let name: String?
        let date: String?
    }

    enum CodingKeys: String, CodingKey {
        case sha
        case htmlUrl = "html_url"
        case commit
    }
}

struct GitHubErrorResponse: Decodable {
    let message: String
}

enum GitHubError: LocalizedError {
    case badResponse
    case rateLimited
    case notFound(owner: String, repo: String)
    case apiError(String)

    var errorDescription: String? {
        switch self {
        case .badResponse:         return "Invalid response from GitHub."
        case .rateLimited:         return "GitHub rate limit hit. Try again shortly."
        case .notFound(let o, let r): return "Repository \(o)/\(r) not found or not public."
        case .apiError(let m):    return "GitHub API error: \(m)"
        }
    }
}

enum RepositoryCheckResult {
    case accessible, notFound, forbidden, invalid, unknown
}
