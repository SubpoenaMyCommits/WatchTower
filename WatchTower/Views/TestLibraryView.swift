import SwiftUI

struct TestLibraryView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        RecordListView(module: .testLibrary)
            .navigationTitle("Test Library")
    }
}
