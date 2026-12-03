import SwiftUI

// BLACKOUT palette: #080808 · #242424 · #484848 · #888888 · #E8E8E8
extension Color {
    static let bkBackground  = Color(hex: "080808")
    static let bkSurface     = Color(hex: "242424")
    static let bkBorder      = Color(hex: "484848")
    static let bkSecondary   = Color(hex: "888888")
    static let bkPrimary     = Color(hex: "E8E8E8")

    init(hex: String) {
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        self.init(
            red:   Double((int >> 16) & 0xFF) / 255,
            green: Double((int >> 8)  & 0xFF) / 255,
            blue:  Double( int        & 0xFF) / 255
        )
    }
}

extension View {
    func blackoutBackground() -> some View {
        self.background(Color.bkBackground)
    }

    func blackoutCard() -> some View {
        self
            .background(Color.bkSurface)
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.bkBorder, lineWidth: 1)
            )
    }
}

// MARK: - Small shared pieces

struct SectionLabel: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 11, weight: .semibold, design: .monospaced))
            .foregroundColor(.bkBorder)
            .tracking(2)
    }
}

struct TagBadge: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.system(size: 9, weight: .bold))
            .foregroundColor(.bkSecondary)
            .padding(.horizontal, 4).padding(.vertical, 1)
            .overlay(RoundedRectangle(cornerRadius: 3).stroke(Color.bkBorder))
    }
}

// "Checked 5 minutes ago" plus a refresh button, shared by the live data screens.
struct SyncStatusView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        HStack(spacing: 8) {
            if appState.isFetchingReleases {
                ProgressView().controlSize(.small)
                Text("Checking…").font(.caption).foregroundColor(.bkSecondary)
            } else if let date = appState.lastSyncDate {
                Text("Checked \(date.formatted(.relative(presentation: .named)))")
                    .font(.caption).foregroundColor(.bkSecondary)
            } else {
                Text("Not checked yet").font(.caption).foregroundColor(.bkSecondary)
            }
            Button {
                appState.refreshAll()
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .buttonStyle(.borderless)
            .disabled(appState.isFetchingReleases)
            .help("Refresh all repositories (⌘R)")
        }
    }
}

func hostName(forLink link: String) -> String {
    link.contains("gitlab.com") ? "GitLab" : "GitHub"
}
