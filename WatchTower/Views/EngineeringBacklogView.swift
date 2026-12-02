import SwiftUI

struct EngineeringBacklogView: View {
    @EnvironmentObject var appState: AppState
    @State private var showingExportPanel = false
    @State private var csvData = ""

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button {
                    csvData = ExportService.exportBacklogCSV(records: appState.records)
                    showingExportPanel = true
                } label: {
                    Label("Export CSV", systemImage: "square.and.arrow.up")
                }
                .foregroundColor(.bkSecondary)
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
            Divider().background(Color.bkBorder)
            RecordListView(module: .engineeringBacklog)
        }
        .navigationTitle("Engineering Backlog")
        .sheet(isPresented: $showingExportPanel) {
            ExportPreviewSheet(title: "Backlog CSV", content: csvData, filename: "watchtower-backlog.csv")
        }
    }
}
