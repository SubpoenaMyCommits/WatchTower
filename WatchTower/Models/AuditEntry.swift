import Foundation

struct AuditEntry: Identifiable, Hashable, Sendable {
    let id: Int64
    let recordID: Int64?        // nil for non-record actions
    let action: AuditAction
    let oldValue: String?
    let newValue: String?
    let actor: String
    let createdAt: Date

    var summary: String {
        switch action {
        case .created:
            return "Record created: \(newValue ?? "")"
        case .statusChanged:
            return "Status: \(oldValue ?? "?") → \(newValue ?? "?")"
        case .evidenceAdded:
            return "Evidence URL added"
        case .evidenceRemoved:
            return "Evidence URL removed"
        case .reviewNoteEdited:
            return "Review note edited"
        case .verifiedSet:
            return "Marked verified"
        case .verifiedCleared:
            return "Verification cleared"
        case .backupCreated:
            return "Backup created"
        case .backupVerified:
            return "Backup verified"
        case .recoveryPerformed:
            return "Recovery copy created"
        case .repositoryAdded:
            return "Repository added: \(newValue ?? "")"
        case .repositoryRemoved:
            return "Repository removed: \(oldValue ?? "")"
        case .releaseFetched:
            return "Releases fetched: \(newValue ?? "")"
        case .gateUpdated:
            return "Gate \(newValue ?? "") updated"
        case .exported:
            return "Data exported: \(newValue ?? "")"
        case .deleted:
            return "Record deleted: \(oldValue ?? "")"
        case .newRelease:
            return "New release: \(newValue ?? "")"
        }
    }
}

enum AuditAction: String, Codable {
    case created           = "created"
    case statusChanged     = "status_changed"
    case evidenceAdded     = "evidence_added"
    case evidenceRemoved   = "evidence_removed"
    case reviewNoteEdited  = "review_note_edited"
    case verifiedSet       = "verified_set"
    case verifiedCleared   = "verified_cleared"
    case backupCreated     = "backup_created"
    case backupVerified    = "backup_verified"
    case recoveryPerformed = "recovery_performed"
    case repositoryAdded   = "repository_added"
    case repositoryRemoved = "repository_removed"
    case releaseFetched    = "release_fetched"
    case gateUpdated       = "gate_updated"
    case exported          = "exported"
    case deleted           = "deleted"
    case newRelease        = "new_release"
}
