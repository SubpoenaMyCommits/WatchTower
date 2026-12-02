import Foundation

struct ProtocolGate: Identifiable, Hashable, Sendable {
    let id: Int64
    var protocolName: String    // "meshcore" or "meshtastic"
    var gateKey: String
    var gateState: GateState
    var notes: String
    var updatedAt: Date

    var label: String { gateKey.replacingOccurrences(of: "_", with: " ").capitalized }
}

enum GateState: String, CaseIterable, Identifiable, Codable {
    case pending  = "pending"
    case pass     = "pass"
    case fail     = "fail"
    case blocked  = "blocked"
    case na       = "n/a"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .pending: return "Pending"
        case .pass:    return "Pass"
        case .fail:    return "Fail"
        case .blocked: return "Blocked"
        case .na:      return "N/A"
        }
    }

    var systemImage: String {
        switch self {
        case .pending: return "clock"
        case .pass:    return "checkmark.circle.fill"
        case .fail:    return "xmark.circle.fill"
        case .blocked: return "exclamationmark.triangle.fill"
        case .na:      return "minus.circle"
        }
    }
}

extension ProtocolGate {
    static let defaultGates: [(protocolName: String, gateKey: String)] = [
        ("meshcore",    "build_verified"),
        ("meshcore",    "unit_tests_pass"),
        ("meshcore",    "regression_clean"),
        ("meshcore",    "hardware_tested"),
        ("meshcore",    "evidence_complete"),
        ("meshcore",    "release_notes_ready"),
        ("meshcore",    "signing_verified"),
        ("meshtastic",  "build_verified"),
        ("meshtastic",  "unit_tests_pass"),
        ("meshtastic",  "regression_clean"),
        ("meshtastic",  "hardware_tested"),
        ("meshtastic",  "evidence_complete"),
        ("meshtastic",  "release_notes_ready"),
        ("meshtastic",  "signing_verified"),
    ]
}
