import SwiftUI

struct EvidenceVaultView: View {
    @EnvironmentObject var appState: AppState

    private var verified: [Record] { appState.records.filter { $0.isVerified } }
    private var withEvidence: [Record] { appState.records.filter { $0.evidenceURL != nil } }
    private var pendingVerification: [Record] {
        appState.records.filter { !$0.isVerified && $0.evidenceURL != nil }
    }

    @State private var searchText = ""
    @State private var showVerifiedOnly = false

    private var filtered: [Record] {
        let base = showVerifiedOnly ? verified : withEvidence
        guard !searchText.isEmpty else { return base }
        return base.filter {
            $0.title.localizedCaseInsensitiveContains(searchText) ||
            ($0.evidenceURL ?? "").localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            headerBar
            Divider().background(Color.bkBorder)
            if filtered.isEmpty {
                Spacer()
                VStack(spacing: 8) {
                    Image(systemName: "archivebox").font(.system(size: 32)).foregroundColor(.bkBorder)
                    Text(withEvidence.isEmpty
                         ? "No evidence URLs recorded. Add HTTPS evidence URLs to records to populate this vault."
                         : "No results.")
                    .font(.caption).foregroundColor(.bkSecondary)
                    .multilineTextAlignment(.center).frame(maxWidth: 320)
                }
                .padding(32)
                Spacer()
            } else {
                List(filtered, id: \.id) { record in
                    EvidenceRowView(record: record)
                }
                .listStyle(.plain)
                .background(Color.bkBackground)
            }
        }
        .background(Color.bkBackground)
        .navigationTitle("Evidence Vault")
    }

    private var headerBar: some View {
        HStack(spacing: 12) {
            SearchBar(text: $searchText)
            Toggle("Verified only", isOn: $showVerifiedOnly)
                .toggleStyle(.checkbox)
                .foregroundColor(.bkSecondary)
                .font(.caption)
            Spacer()
            statBadge("\(verified.count)", "Verified")
            statBadge("\(pendingVerification.count)", "Pending")
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
    }

    private func statBadge(_ value: String, _ label: String) -> some View {
        HStack(spacing: 4) {
            Text(value).font(.system(size: 13, weight: .bold, design: .monospaced)).foregroundColor(.bkPrimary)
            Text(label).font(.caption2).foregroundColor(.bkSecondary)
        }
    }
}

struct EvidenceRowView: View {
    let record: Record

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: record.isVerified ? "checkmark.seal.fill" : "checkmark.seal")
                .foregroundColor(record.isVerified ? .bkPrimary : .bkBorder)
                .font(.system(size: 16))
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 4) {
                Text(record.title)
                    .font(.system(size: 13, weight: .medium)).foregroundColor(.bkPrimary)
                if let url = record.evidenceURL {
                    if let link = URL(string: url) {
                        Link(url, destination: link)
                            .font(.system(size: 11, design: .monospaced)).foregroundColor(.bkSecondary)
                    } else {
                        Text(url)
                            .font(.system(size: 11, design: .monospaced)).foregroundColor(.bkBorder)
                    }
                }
                HStack(spacing: 8) {
                    Text(record.module.displayName).font(.caption2).foregroundColor(.bkBorder)
                    Text(record.status.label).font(.caption2).foregroundColor(.bkBorder)
                    if let note = record.reviewNote {
                        Text(note).font(.caption2).foregroundColor(.bkSecondary).lineLimit(1)
                    }
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(record.updatedAt, style: .date)
                    .font(.caption2).foregroundColor(.bkBorder)
                if let url = record.evidenceURL {
                    let isHTTPS = url.lowercased().hasPrefix("https://")
                    Text(isHTTPS ? "HTTPS" : "⚠ Not HTTPS")
                        .font(.system(size: 9)).foregroundColor(isHTTPS ? .bkBorder : .bkSecondary)
                }
            }
        }
        .padding(.vertical, 8)
    }
}
