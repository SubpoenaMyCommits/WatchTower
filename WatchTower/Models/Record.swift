import Foundation

struct Record: Identifiable, Hashable, Sendable {
    let id: Int64
    var module: Module
    var workspace: Workspace
    var title: String
    var body: String
    var status: RecordStatus
    var priority: Int           // 0 = normal, 1 = high, 2 = critical
    let createdAt: Date
    var updatedAt: Date
    var isVerified: Bool
    var evidenceURL: String?    // must be HTTPS when present
    var reviewNote: String?
    var versionTag: String?
    var protocolName: String?

    var draftTitle: String?     // preserved when a save fails
    var draftBody: String?

    static func empty(module: Module, workspace: Workspace) -> Record {
        Record(
            id: 0,
            module: module,
            workspace: workspace,
            title: "",
            body: "",
            status: .open,
            priority: 0,
            createdAt: Date(),
            updatedAt: Date(),
            isVerified: false,
            evidenceURL: nil,
            reviewNote: nil,
            versionTag: nil,
            protocolName: nil
        )
    }
}

enum RecordStatus: String, CaseIterable, Identifiable, Codable {
    case open        = "open"
    case inProgress  = "in_progress"
    case resolved    = "resolved"
    case closed      = "closed"
    case blocked     = "blocked"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .open:       return "Open"
        case .inProgress: return "In Progress"
        case .resolved:   return "Resolved"
        case .closed:     return "Closed"
        case .blocked:    return "Blocked"
        }
    }
}

enum Module: String, CaseIterable, Identifiable, Hashable, Codable {
    // overview & release
    case commandCenter       = "command_center"
    case releaseRadar        = "release_radar"
    case releaseGate         = "release_gate"
    // repositories & changes
    case repositoryRegistry  = "repository_registry"
    case commitIntelligence  = "commit_intelligence"
    case bugIntelligence     = "bug_intelligence"
    case featureRadar        = "feature_radar"
    // engineering & verification
    case regressionLab       = "regression_lab"
    case hardwareMatrix      = "hardware_matrix"
    case protocolIntelligence = "protocol_intelligence"
    case engineeringBacklog  = "engineering_backlog"
    case testLibrary         = "test_library"
    // security, evidence, history
    case securityCenter      = "security_center"
    case evidenceVault       = "evidence_vault"
    case auditHistory        = "audit_history"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .commandCenter:        return "Command Center"
        case .releaseRadar:         return "Release Radar"
        case .releaseGate:          return "Release Gate"
        case .repositoryRegistry:   return "Repository Registry"
        case .commitIntelligence:   return "Commit Intelligence"
        case .bugIntelligence:      return "Bug Intelligence"
        case .featureRadar:         return "Feature Radar"
        case .regressionLab:        return "Regression Lab"
        case .hardwareMatrix:       return "Hardware Matrix"
        case .protocolIntelligence: return "Protocol Intelligence"
        case .engineeringBacklog:   return "Engineering Backlog"
        case .testLibrary:          return "Test Library"
        case .securityCenter:       return "Security Center"
        case .evidenceVault:        return "Evidence Vault"
        case .auditHistory:         return "Audit History"
        }
    }

    var systemImage: String {
        switch self {
        case .commandCenter:        return "command"
        case .releaseRadar:         return "antenna.radiowaves.left.and.right"
        case .releaseGate:          return "checkmark.shield"
        case .repositoryRegistry:   return "externaldrive.connected.to.line.below"
        case .commitIntelligence:   return "arrow.triangle.branch"
        case .bugIntelligence:      return "ladybug"
        case .featureRadar:         return "scope"
        case .regressionLab:        return "testtube.2"
        case .hardwareMatrix:       return "cpu"
        case .protocolIntelligence: return "network"
        case .engineeringBacklog:   return "list.bullet.clipboard"
        case .testLibrary:          return "checkmark.rectangle.stack"
        case .securityCenter:       return "lock.shield"
        case .evidenceVault:        return "archivebox"
        case .auditHistory:         return "clock.arrow.circlepath"
        }
    }

    var section: ModuleSection {
        switch self {
        case .commandCenter, .releaseRadar, .releaseGate:
            return .overview
        case .repositoryRegistry, .commitIntelligence, .bugIntelligence, .featureRadar:
            return .repositories
        case .regressionLab, .hardwareMatrix, .protocolIntelligence, .engineeringBacklog, .testLibrary:
            return .engineering
        case .securityCenter, .evidenceVault, .auditHistory:
            return .security
        }
    }
}

enum ModuleSection: String, CaseIterable {
    case overview     = "Overview & Release"
    case repositories = "Repositories & Changes"
    case engineering  = "Engineering & Verification"
    case security     = "Security, Evidence & History"

    var modules: [Module] {
        Module.allCases.filter { $0.section == self }
    }
}

enum Workspace: String, CaseIterable, Identifiable, Codable {
    case meshcore    = "meshcore"
    case meshtastic  = "meshtastic"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .meshcore:   return "MeshCore"
        case .meshtastic: return "Meshtastic"
        }
    }
}
