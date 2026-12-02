import SwiftUI

struct CommitIntelligenceView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        VStack(spacing: 0) {
            liveDataBanner("Commit monitoring requires scheduled collection. Register repositories and activate collection to begin.")
            RecordListView(module: .commitIntelligence)
        }
        .navigationTitle("Commit Intelligence")
    }
}

// MARK: - Shared banner used by modules that await live data

func liveDataBanner(_ message: String) -> some View {
    HStack(spacing: 8) {
        Image(systemName: "clock.badge.exclamationmark")
            .foregroundColor(.bkBorder)
        Text(message)
            .font(.caption)
            .foregroundColor(.bkSecondary)
        Spacer()
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 8)
    .background(Color.bkSurface)
    .overlay(Rectangle().frame(height: 1).foregroundColor(.bkBorder), alignment: .bottom)
}
