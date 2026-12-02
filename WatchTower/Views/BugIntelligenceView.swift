import SwiftUI

struct BugIntelligenceView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        RecordListView(module: .bugIntelligence)
            .navigationTitle("Bug Intelligence")
    }
}
