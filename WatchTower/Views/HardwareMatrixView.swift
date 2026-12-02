import SwiftUI

struct HardwareMatrixView: View {
    @EnvironmentObject var appState: AppState

    private var hardwareRecords: [Record] {
        appState.records.filter { $0.module == .hardwareMatrix }
    }

    @State private var showingExportPanel = false
    @State private var csvData = ""

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Divider().background(Color.bkBorder)
            if hardwareRecords.isEmpty {
                Spacer()
                VStack(spacing: 8) {
                    Image(systemName: "cpu").font(.system(size: 32)).foregroundColor(.bkBorder)
                    Text("No hardware entries. Add records to track device compatibility.")
                        .font(.caption).foregroundColor(.bkSecondary).multilineTextAlignment(.center).frame(maxWidth: 300)
                }
                .padding(32)
                Spacer()
            } else {
                List(hardwareRecords, id: \.id) { record in
                    HardwareRowView(record: record)
                }
                .listStyle(.plain)
                .background(Color.bkBackground)
            }
        }
        .background(Color.bkBackground)
        .navigationTitle("Hardware Matrix")
        .sheet(isPresented: $showingExportPanel) {
            ExportPreviewSheet(title: "Hardware CSV", content: csvData, filename: "watchtower-hardware.csv")
        }
    }

    private var toolbar: some View {
        HStack {
            Text("\(hardwareRecords.count) device\(hardwareRecords.count == 1 ? "" : "s")")
                .font(.caption).foregroundColor(.bkSecondary)
            Spacer()
            Button {
                csvData = ExportService.exportHardwareCSV(records: appState.records)
                showingExportPanel = true
            } label: {
                Label("Export CSV", systemImage: "square.and.arrow.up")
            }
            .foregroundColor(.bkSecondary)
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
    }
}

struct HardwareRowView: View {
    let record: Record

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(statusFill(record.status))
                .frame(width: 8, height: 8)
            VStack(alignment: .leading, spacing: 2) {
                Text(record.title).font(.system(size: 13, weight: .medium)).foregroundColor(.bkPrimary)
                HStack(spacing: 8) {
                    if let proto = record.protocolName {
                        Text(proto.capitalized).font(.caption2).foregroundColor(.bkBorder)
                    }
                    Text(record.status.label).font(.caption2).foregroundColor(.bkSecondary)
                    if let note = record.reviewNote, !note.isEmpty {
                        Text(note).font(.caption2).foregroundColor(.bkSecondary).lineLimit(1)
                    }
                }
            }
            Spacer()
            Text(record.updatedAt, style: .date).font(.caption2).foregroundColor(.bkBorder)
        }
        .padding(.vertical, 6)
    }

    private func statusFill(_ s: RecordStatus) -> Color {
        switch s {
        case .resolved:   return .bkPrimary
        case .open:       return .bkBorder
        case .blocked:    return .bkSecondary
        default:          return .bkBorder
        }
    }
}

struct ExportPreviewSheet: View {
    let title: String
    let content: String
    let filename: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(title).font(.headline).foregroundColor(.bkPrimary)
                Spacer()
                Button("Save…") { save() }.foregroundColor(.bkSecondary)
                Button { dismiss() } label: {
                    Image(systemName: "xmark").foregroundColor(.bkSecondary)
                }.buttonStyle(.plain)
            }
            .padding(16).background(Color.bkSurface)
            Divider().background(Color.bkBorder)
            ScrollView {
                Text(content)
                    .font(.system(size: 11, design: .monospaced)).foregroundColor(.bkPrimary)
                    .textSelection(.enabled).padding(16)
            }
        }
        .frame(minWidth: 500, minHeight: 400)
        .background(Color.bkBackground)
        .preferredColorScheme(.dark)
    }

    private func save() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = filename
        panel.allowedContentTypes = [.commaSeparatedText]
        if panel.runModal() == .OK, let url = panel.url {
            try? content.write(to: url, atomically: true, encoding: .utf8)
            dismiss()
        }
    }
}
