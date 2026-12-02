import Foundation

struct ExportService {

    // MARK: - JSON record export

    static func exportRecordsJSON(records: [Record], gates: [ProtocolGate]) throws -> Data {
        var obj: [String: Any] = [:]
        obj["exportedAt"] = ISO8601DateFormatter().string(from: Date())
        obj["schemaVersion"] = Database.shared.userVersion
        obj["records"] = records.map { r in
            [
                "id":          r.id,
                "module":      r.module.rawValue,
                "workspace":   r.workspace.rawValue,
                "title":       r.title,
                "body":        r.body,
                "status":      r.status.rawValue,
                "priority":    r.priority,
                "createdAt":   ISO8601DateFormatter().string(from: r.createdAt),
                "updatedAt":   ISO8601DateFormatter().string(from: r.updatedAt),
                "isVerified":  r.isVerified,
                "evidenceURL": r.evidenceURL as Any,
                "reviewNote":  r.reviewNote as Any,
                "versionTag":  r.versionTag as Any
            ] as [String: Any]
        }
        obj["protocolGates"] = gates.map { g in
            [
                "protocol":   g.protocolName,
                "gateKey":    g.gateKey,
                "state":      g.gateState.rawValue,
                "notes":      g.notes,
                "updatedAt":  ISO8601DateFormatter().string(from: g.updatedAt)
            ]
        }
        return try JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys])
    }

    // MARK: - Backlog CSV

    static func exportBacklogCSV(records: [Record]) -> String {
        var lines = ["priority,status,module,workspace,title,version_tag,updated_at"]
        let sorted = records
            .filter { $0.module == .engineeringBacklog }
            .sorted { $0.priority > $1.priority }
        let df = ISO8601DateFormatter()
        for r in sorted {
            let cols = [
                "\(r.priority)",
                r.status.rawValue,
                r.module.rawValue,
                r.workspace.rawValue,
                csvEscape(r.title),
                r.versionTag.map { csvEscape($0) } ?? "",
                df.string(from: r.updatedAt)
            ]
            lines.append(cols.joined(separator: ","))
        }
        return lines.joined(separator: "\n")
    }

    // MARK: - Hardware CSV

    static func exportHardwareCSV(records: [Record]) -> String {
        var lines = ["device,protocol,status,notes,updated_at"]
        let sorted = records.filter { $0.module == .hardwareMatrix }
        let df = ISO8601DateFormatter()
        for r in sorted {
            let cols = [
                csvEscape(r.title),
                r.protocolName ?? "",
                r.status.rawValue,
                csvEscape(r.reviewNote ?? ""),
                df.string(from: r.updatedAt)
            ]
            lines.append(cols.joined(separator: ","))
        }
        return lines.joined(separator: "\n")
    }

    // MARK: - Historical counts (all records by module x status)

    static func exportHistoricalCountsCSV(records: [Record]) -> String {
        var lines = ["module,workspace,status,count"]
        var counts: [String: Int] = [:]
        for r in records {
            let key = "\(r.module.rawValue),\(r.workspace.rawValue),\(r.status.rawValue)"
            counts[key, default: 0] += 1
        }
        for (key, count) in counts.sorted(by: { $0.key < $1.key }) {
            lines.append("\(key),\(count)")
        }
        return lines.joined(separator: "\n")
    }

    // MARK: - Helpers

    private static func csvEscape(_ s: String) -> String {
        let needs = s.contains(",") || s.contains("\"") || s.contains("\n")
        if !needs { return s }
        return "\"\(s.replacingOccurrences(of: "\"", with: "\"\""))\""
    }
}
