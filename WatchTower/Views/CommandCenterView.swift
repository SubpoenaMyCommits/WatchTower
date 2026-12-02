import SwiftUI

struct CommandCenterView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                    statCard("Total Records", value: "\(appState.records.count)", icon: "doc.text")
                    statCard("Open",          value: "\(openCount)",              icon: "circle")
                    statCard("Blocked",       value: "\(blockedCount)",           icon: "exclamationmark.triangle")
                    statCard("Verified",      value: "\(verifiedCount)",          icon: "checkmark.seal.fill")
                    statCard("Repositories",  value: "\(appState.repositories.count)", icon: "externaldrive.connected.to.line.below")
                    statCard("Releases",      value: "\(appState.releases.count)",     icon: "antenna.radiowaves.left.and.right")
                }

                gatesRow

                recentActivity
            }
            .padding(24)
        }
        .background(Color.bkBackground)
        .navigationTitle("Command Center — \(appState.workspace.displayName)")
    }

    // MARK: - Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("NOTORYX WATCHTOWER")
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundColor(.bkBorder)
                .tracking(2)
            Text("Command Center")
                .font(.largeTitle.weight(.bold))
                .foregroundColor(.bkPrimary)
            Text(appState.workspace.displayName)
                .font(.subheadline)
                .foregroundColor(.bkSecondary)
        }
    }

    private var gatesRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("RELEASE GATES")
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundColor(.bkBorder)
                .tracking(2)

            let pass    = appState.gates.filter { $0.gateState == .pass }.count
            let total   = appState.gates.count
            let blocked = appState.gates.filter { $0.gateState == .blocked || $0.gateState == .fail }.count

            HStack(spacing: 12) {
                gateIndicator("Pass",    count: pass,    icon: "checkmark.circle.fill")
                gateIndicator("Blocked", count: blocked, icon: "exclamationmark.triangle.fill")
                gateIndicator("Total",   count: total,   icon: "circle.grid.3x3")
                Spacer()
                let pct = total > 0 ? Int(Double(pass) / Double(total) * 100) : 0
                Text("\(pct)% complete")
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundColor(blocked > 0 ? .bkSecondary : .bkPrimary)
            }
            .padding(16)
            .blackoutCard()
        }
    }

    private var recentActivity: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("RECENT ACTIVITY")
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundColor(.bkBorder)
                .tracking(2)

            ForEach(appState.auditLog.prefix(8)) { entry in
                HStack(spacing: 8) {
                    Image(systemName: "clock")
                        .font(.caption)
                        .foregroundColor(.bkBorder)
                    Text(entry.summary)
                        .font(.system(size: 12))
                        .foregroundColor(.bkSecondary)
                    Spacer()
                    Text(entry.createdAt, style: .relative)
                        .font(.caption2)
                        .foregroundColor(.bkBorder)
                }
                .padding(.vertical, 4)
                Divider().background(Color.bkBorder)
            }

            if appState.auditLog.isEmpty {
                Text("No activity yet.")
                    .font(.caption)
                    .foregroundColor(.bkBorder)
                    .padding(.vertical, 8)
            }
        }
    }

    // MARK: - Helpers

    private var openCount: Int {
        appState.records.filter { $0.status == .open || $0.status == .inProgress }.count
    }
    private var blockedCount: Int {
        appState.records.filter { $0.status == .blocked }.count
    }
    private var verifiedCount: Int {
        appState.records.filter { $0.isVerified }.count
    }

    private func statCard(_ label: String, value: String, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .foregroundColor(.bkBorder)
                Spacer()
            }
            Text(value)
                .font(.system(size: 28, weight: .bold, design: .monospaced))
                .foregroundColor(.bkPrimary)
            Text(label)
                .font(.caption)
                .foregroundColor(.bkSecondary)
        }
        .padding(16)
        .blackoutCard()
    }

    private func gateIndicator(_ label: String, count: Int, icon: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon).foregroundColor(.bkBorder).font(.system(size: 14))
            VStack(alignment: .leading, spacing: 1) {
                Text("\(count)").font(.system(size: 16, weight: .semibold, design: .monospaced)).foregroundColor(.bkPrimary)
                Text(label).font(.caption2).foregroundColor(.bkSecondary)
            }
        }
    }
}
