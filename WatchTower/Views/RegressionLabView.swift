import SwiftUI

struct RegressionLabView: View {
    @EnvironmentObject var appState: AppState

    private var regressionRecords: [Record] {
        appState.records.filter { $0.module == .regressionLab }
    }

    @State private var showingExportPanel = false
    @State private var reportText = ""

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("\(regressionRecords.count) regression\(regressionRecords.count == 1 ? "" : "s")")
                    .font(.caption).foregroundColor(.bkSecondary)
                Spacer()
                Button {
                    reportText = ReportService.readinessReport(
                        workspace: appState.workspace,
                        gates: appState.gates,
                        records: appState.records,
                        releases: appState.releases
                    )
                    showingExportPanel = true
                } label: {
                    Label("Readiness Report", systemImage: "doc.text")
                }
                .foregroundColor(.bkSecondary)
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
            Divider().background(Color.bkBorder)
            RecordListView(module: .regressionLab)
        }
        .navigationTitle("Regression Lab")
        .sheet(isPresented: $showingExportPanel) {
            MarkdownReportSheet(title: "Readiness Report", markdown: reportText)
        }
    }
}
