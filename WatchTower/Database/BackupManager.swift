import Foundation
import CryptoKit

final class BackupManager {
    static let shared = BackupManager()
    private let db = Database.shared

    private var backupDirectory: URL {
        db.databaseURL
            .deletingLastPathComponent()
            .appendingPathComponent("backups", isDirectory: true)
    }

    private init() {
        try? FileManager.default.createDirectory(
            at: backupDirectory,
            withIntermediateDirectories: true
        )
    }

    // MARK: - Create

    func createBackup() throws -> Backup {
        let src = db.databaseURL
        guard FileManager.default.fileExists(atPath: src.path) else {
            throw BackupError.sourceMissing
        }

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd_HHmmss"
        let stamp = formatter.string(from: Date())
        let destName = "watchtower_\(stamp).sqlite"
        let dest = backupDirectory.appendingPathComponent(destName)

        // Guard against overwrite
        guard !FileManager.default.fileExists(atPath: dest.path) else {
            throw BackupError.destinationExists(dest.path)
        }

        try FileManager.default.copyItem(at: src, to: dest)

        let attrs = try FileManager.default.attributesOfItem(atPath: dest.path)
        let size = (attrs[.size] as? Int64) ?? 0
        let checksum = try sha256(url: dest)

        let id = db.insert(
            """
            INSERT INTO backups (path, created_at, size_bytes, is_verified, schema_version, checksum)
            VALUES (?, ?, ?, 0, ?, ?)
            """,
            bindings: [
                .text(dest.path),
                .int(Date().unixTimestamp),
                .int(size),
                .int(Int64(db.userVersion)),
                .text(checksum)
            ]
        )

        db.exec(
            "INSERT INTO audit_log (record_id, action, new_value, actor, created_at) VALUES (NULL, ?, ?, 'system', ?)",
            bindings: [.text(AuditAction.backupCreated.rawValue), .text(destName), .int(Date().unixTimestamp)]
        )

        return Backup(
            id: id,
            path: dest.path,
            createdAt: Date(),
            sizeBytes: size,
            isVerified: false,
            schemaVersion: db.userVersion,
            checksum: checksum
        )
    }

    // MARK: - Verify

    func verifyBackup(_ backup: Backup) throws -> Bool {
        guard FileManager.default.fileExists(atPath: backup.path) else {
            throw BackupError.sourceMissing
        }
        guard let storedChecksum = backup.checksum else { return false }
        let currentChecksum = try sha256(url: URL(fileURLWithPath: backup.path))
        let isValid = currentChecksum == storedChecksum

        db.exec(
            "UPDATE backups SET is_verified = ? WHERE id = ?",
            bindings: [.bool(isValid), .int(backup.id)]
        )

        if isValid {
            db.exec(
                "INSERT INTO audit_log (record_id, action, new_value, actor, created_at) VALUES (NULL, ?, ?, 'user', ?)",
                bindings: [.text(AuditAction.backupVerified.rawValue), .text(backup.filename), .int(Date().unixTimestamp)]
            )
        }
        return isValid
    }

    // MARK: - Recovery copy (validated separate copy, offline restore)

    func createRecoveryCopy(from backup: Backup, to destination: URL) throws {
        guard FileManager.default.fileExists(atPath: backup.path) else {
            throw BackupError.sourceMissing
        }
        guard !FileManager.default.fileExists(atPath: destination.path) else {
            throw BackupError.destinationExists(destination.path)
        }

        // Verify before copying
        if let storedChecksum = backup.checksum {
            let currentChecksum = try sha256(url: URL(fileURLWithPath: backup.path))
            guard currentChecksum == storedChecksum else {
                throw BackupError.checksumMismatch
            }
        }

        try FileManager.default.copyItem(
            atPath: backup.path,
            toPath: destination.path
        )

        db.exec(
            "INSERT INTO audit_log (record_id, action, old_value, new_value, actor, created_at) VALUES (NULL, ?, ?, ?, 'user', ?)",
            bindings: [
                .text(AuditAction.recoveryPerformed.rawValue),
                .text(backup.filename),
                .text(destination.lastPathComponent),
                .int(Date().unixTimestamp)
            ]
        )
    }

    // MARK: - Load all backups

    func allBackups() -> [Backup] {
        db.query("SELECT * FROM backups ORDER BY created_at DESC").compactMap { row in
            guard let id   = row["id"]?.int64,
                  let path = row["path"]?.string,
                  let ts   = row["created_at"]?.int64,
                  let size = row["size_bytes"]?.int64,
                  let sv   = row["schema_version"]?.int64 else { return nil }
            return Backup(
                id: id,
                path: path,
                createdAt: Date(unix: ts),
                sizeBytes: size,
                isVerified: (row["is_verified"]?.int64 ?? 0) != 0,
                schemaVersion: Int(sv),
                checksum: row["checksum"]?.string
            )
        }
    }

    // MARK: - Helpers

    private func sha256(url: URL) throws -> String {
        let data = try Data(contentsOf: url)
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}

enum BackupError: LocalizedError {
    case sourceMissing
    case destinationExists(String)
    case checksumMismatch
    case schemaVersionMismatch

    var errorDescription: String? {
        switch self {
        case .sourceMissing:               return "Database file not found."
        case .destinationExists(let path): return "Destination already exists: \(path)"
        case .checksumMismatch:            return "Backup checksum mismatch — file may be corrupted."
        case .schemaVersionMismatch:       return "Schema version mismatch."
        }
    }
}
