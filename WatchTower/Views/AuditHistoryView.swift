import SwiftUI

struct AuditHistoryView: View {
    @EnvironmentObject var appState: AppState
    @State private var searchText = ""
    @State private var actionFilter: AuditAction? = nil

    private var filtered: [AuditEntry] {
        appState.auditLog
            .filter { actionFilter == nil || $0.action == actionFilter }
            .filter { searchText.isEmpty || $0.summary.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                SearchBar(text: $searchText)
                Picker("Action", selection: $actionFilter) {
                    Text("All").tag(AuditAction?.none)
                    Text("Records").tag(AuditAction?.some(.created))
                    Text("Evidence").tag(AuditAction?.some(.evidenceAdded))
                    Text("Backups").tag(AuditAction?.some(.backupCreated))
                    Text("Releases").tag(AuditAction?.some(.releaseFetched))
                }
                .labelsHidden()
                .frame(width: 110)
                Spacer()
                Text("\(filtered.count) entries").font(.caption).foregroundColor(.bkSecondary)
            }
            .padding(.horizontal, 16).padding(.vertical, 8)

            Divider().background(Color.bkBorder)

            if filtered.isEmpty {
                Spacer()
                Text("No audit entries.").font(.caption).foregroundColor(.bkSecondary)
                Spacer()
            } else {
                List(filtered, id: \.id) { entry in
                    AuditRowView(entry: entry)
                }
                .listStyle(.plain)
                .background(Color.bkBackground)
            }
        }
        .background(Color.bkBackground)
        .navigationTitle("Audit History")
    }
}

struct AuditRowView: View {
    let entry: AuditEntry

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text(entry.createdAt.formatted(.dateTime.month(.abbreviated).day().hour().minute()))
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(.bkBorder)
                .frame(width: 110, alignment: .leading)

            VStack(alignment: .leading, spacing: 2) {
                Text(entry.summary)
                    .font(.system(size: 12))
                    .foregroundColor(.bkPrimary)
                if let old = entry.oldValue, let new = entry.newValue {
                    Text("\(old) → \(new)")
                        .font(.caption2)
                        .foregroundColor(.bkSecondary)
                } else if let val = entry.newValue ?? entry.oldValue {
                    Text(val).font(.caption2).foregroundColor(.bkSecondary)
                }
            }
            Spacer()
            if let rid = entry.recordID {
                Text("#\(rid)").font(.caption2).foregroundColor(.bkBorder)
            }
        }
        .padding(.vertical, 5)
    }
}
