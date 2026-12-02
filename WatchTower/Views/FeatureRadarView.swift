import SwiftUI

struct FeatureRadarView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        RecordListView(module: .featureRadar)
            .navigationTitle("Feature Radar")
    }
}
