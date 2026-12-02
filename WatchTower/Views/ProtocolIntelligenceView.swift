import SwiftUI

struct ProtocolIntelligenceView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        RecordListView(module: .protocolIntelligence)
            .navigationTitle("Protocol Intelligence")
    }
}
