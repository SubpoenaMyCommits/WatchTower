import Foundation

// Host-neutral shapes that both GitHub and GitLab results are converted into.

struct RemoteRelease: Sendable {
    let tagName: String
    let name: String
    let body: String
    let publishedAt: String
    let htmlURL: String
    let isPrerelease: Bool
}

struct RemoteCommit: Sendable {
    let sha: String
    let message: String
    let author: String
    let committedAt: String
    let htmlURL: String
}

enum RepositoryService {

    static func fetchReleases(for repository: Repository, gitLabToken: String?) async throws -> [RemoteRelease] {
        switch repository.host {
        case .github:
            return try await GitHubService.shared
                .fetchReleases(owner: repository.owner, repo: repository.repo)
                .map {
                    RemoteRelease(
                        tagName: $0.tagName,
                        name: $0.name ?? "",
                        body: $0.body ?? "",
                        publishedAt: ISODate.normalize($0.publishedAt ?? ""),
                        htmlURL: $0.htmlUrl,
                        isPrerelease: $0.prerelease
                    )
                }
        case .gitlab:
            return try await GitLabService.shared
                .fetchReleases(owner: repository.owner, repo: repository.repo, token: gitLabToken)
                .map {
                    RemoteRelease(
                        tagName: $0.tagName,
                        name: $0.name ?? "",
                        body: $0.description ?? "",
                        publishedAt: ISODate.normalize($0.releasedAt ?? ""),
                        htmlURL: $0.links?.selfURL ?? "\(repository.htmlURL)/-/releases",
                        isPrerelease: looksLikePrerelease($0.tagName)
                    )
                }
        }
    }

    static func fetchCommits(for repository: Repository, gitLabToken: String?) async throws -> [RemoteCommit] {
        switch repository.host {
        case .github:
            return try await GitHubService.shared
                .fetchCommits(owner: repository.owner, repo: repository.repo)
                .map {
                    RemoteCommit(
                        sha: $0.sha,
                        message: $0.commit.message,
                        author: $0.commit.author?.name ?? "",
                        committedAt: ISODate.normalize($0.commit.author?.date ?? ""),
                        htmlURL: $0.htmlUrl
                    )
                }
        case .gitlab:
            return try await GitLabService.shared
                .fetchCommits(owner: repository.owner, repo: repository.repo, token: gitLabToken)
                .map {
                    RemoteCommit(
                        sha: $0.id,
                        message: $0.message ?? $0.title ?? "",
                        author: $0.authorName ?? "",
                        committedAt: ISODate.normalize($0.committedDate ?? ""),
                        htmlURL: $0.webUrl ?? "\(repository.htmlURL)/-/commit/\($0.id)"
                    )
                }
        }
    }

    static func check(host: RepositoryHost, owner: String, repo: String, gitLabToken: String?) async -> RepositoryCheckResult {
        switch host {
        case .github: return await GitHubService.shared.checkRepository(owner: owner, repo: repo)
        case .gitlab: return await GitLabService.shared.checkProject(owner: owner, repo: repo, token: gitLabToken)
        }
    }

    // GitLab has no prerelease flag, so the tag name decides.
    static func looksLikePrerelease(_ tag: String) -> Bool {
        tag.range(
            of: "(^|[^a-z])(alpha|beta|rc|dev|test|pre|preview|prerelease|nightly)([^a-z]|$)",
            options: [.regularExpression, .caseInsensitive]
        ) != nil
    }
}

enum ISODate {
    static func parse(_ string: String) -> Date? {
        guard !string.isEmpty else { return nil }
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: string) { return d }
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: string)
    }

    // Stored dates are sorted as text, so every one is rewritten to UTC in one format.
    static func normalize(_ string: String) -> String {
        guard let date = parse(string) else { return string }
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f.string(from: date)
    }
}
