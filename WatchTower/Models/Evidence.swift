import Foundation

struct Evidence: Identifiable, Hashable, Sendable {
    let id: Int64
    let recordID: Int64
    var url: String
    var label: String
    let addedAt: Date

    var isValidHTTPS: Bool {
        guard let u = URL(string: url) else { return false }
        return u.scheme?.lowercased() == "https"
    }
}

struct Backup: Identifiable, Hashable, Sendable {
    let id: Int64
    let path: String
    let createdAt: Date
    let sizeBytes: Int64
    var isVerified: Bool
    let schemaVersion: Int
    var checksum: String?

    var sizeFormatted: String {
        let mb = Double(sizeBytes) / 1_048_576
        if mb < 1 { return "\(sizeBytes / 1024) KB" }
        return String(format: "%.1f MB", mb)
    }

    var filename: String {
        URL(fileURLWithPath: path).lastPathComponent
    }
}
