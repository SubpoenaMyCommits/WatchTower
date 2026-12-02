import SwiftUI

struct ReleaseGateView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedGate: ProtocolGate?
    @State private var showingReport = false
    @State private var reportText = ""

    var body: some View {
        HSplitView {
            gateList
                .frame(minWidth: 260, maxWidth: 320)
            detailPanel
        }
        .background(Color.bkBackground)
        .navigationTitle("Release Gate")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    reportText = ReportService.readinessReport(
                        workspace: appState.workspace,
                        gates: appState.gates,
                        records: appState.records,
                        releases: appState.releases
                    )
                    showingReport = true
                } label: {
                    Label("Report", systemImage: "doc.text")
                }
            }
        }
        .sheet(isPresented: $showingReport) {
            MarkdownReportSheet(title: "Readiness Report", markdown: reportText)
        }
    }

    private var gateList: some View {
        VStack(spacing: 0) {
            summaryRow
                .padding(12)
            Divider().background(Color.bkBorder)
            List(appState.gates, id: \.id, selection: $selectedGate) { gate in
                HStack(spacing: 8) {
                    Image(systemName: gate.gateState.systemImage)
                        .foregroundColor(stateColor(gate.gateState))
                        .frame(width: 16)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(gate.label)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.bkPrimary)
                        if !gate.notes.isEmpty {
                            Text(gate.notes)
                                .font(.caption2)
                                .foregroundColor(.bkSecondary)
                                .lineLimit(1)
                        }
                    }
                    Spacer()
                }
                .tag(gate)
                .padding(.vertical, 3)
            }
            .listStyle(.plain)
            .background(Color.bkBackground)
        }
    }

    private var summaryRow: some View {
        let pass    = appState.gates.filter { $0.gateState == .pass }.count
        let total   = appState.gates.count
        let blocked = appState.gates.filter { $0.gateState == .blocked || $0.gateState == .fail }.count
        let ready   = blocked == 0 && pass == total && total > 0

        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(ready ? "READY" : "NOT READY")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(.bkPrimary)
                Text("\(pass)/\(total) gates pass")
                    .font(.caption)
                    .foregroundColor(.bkSecondary)
            }
            Spacer()
            Image(systemName: ready ? "checkmark.shield.fill" : "xmark.shield")
                .foregroundColor(.bkPrimary)
                .font(.title3)
        }
    }

    @ViewBuilder
    private var detailPanel: some View {
        if var gate = selectedGate {
            GateEditView(gate: gate) { updated in
                appState.updateGate(updated)
                selectedGate = updated
            }
        } else {
            VStack {
                Image(systemName: "checkmark.shield")
                    .font(.system(size: 48)).foregroundColor(.bkBorder)
                Text("Select a gate to update it")
                    .foregroundColor(.bkSecondary).padding(.top, 8)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.bkBackground)
        }
    }

    private func stateColor(_ state: GateState) -> Color {
        switch state {
        case .pass:    return .bkPrimary
        case .fail:    return .bkPrimary
        case .blocked: return .bkSecondary
        case .pending: return .bkBorder
        case .na:      return .bkBorder
        }
    }
}

struct GateEditView: View {
    @State var gate: ProtocolGate
    let onSave: (ProtocolGate) -> Void

    @State private var editState: GateState = .pending
    @State private var editNotes = ""
    @State private var isDirty = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                Text("GATE").font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundColor(.bkBorder).tracking(2)
                Text(gate.label)
                    .font(.title2.bold()).foregroundColor(.bkPrimary)
                Text(gate.protocolName.capitalized)
                    .font(.caption).foregroundColor(.bkSecondary)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("State").font(.caption).foregroundColor(.bkSecondary)
                Picker("", selection: $editState) {
                    ForEach(GateState.allCases) { s in
                        Label(s.label, systemImage: s.systemImage).tag(s)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: editState) { _ in isDirty = true }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Notes").font(.caption).foregroundColor(.bkSecondary)
                TextEditor(text: $editNotes)
                    .frame(height: 80)
                    .background(Color.bkSurface)
                    .cornerRadius(6)
                    .foregroundColor(.bkPrimary)
                    .onChange(of: editNotes) { _ in isDirty = true }
            }

            HStack {
                Spacer()
                Button("Revert") { populateFields() }
                    .foregroundColor(.bkSecondary).disabled(!isDirty)
                Button("Save") { save() }
                    .disabled(!isDirty).buttonStyle(.borderedProminent)
            }

            metaField("Updated", gate.updatedAt.formatted(date: .abbreviated, time: .shortened))
            Spacer()
        }
        .padding(24)
        .background(Color.bkBackground)
        .onAppear { populateFields() }
        .onChange(of: gate.id) { _ in populateFields() }
    }

    private func save() {
        var updated = gate
        updated.gateState = editState
        updated.notes     = editNotes
        onSave(updated)
        gate = updated
        isDirty = false
    }

    private func populateFields() {
        editState = gate.gateState
        editNotes = gate.notes
        isDirty = false
    }

    private func metaField(_ label: String, _ value: String) -> some View {
        HStack(spacing: 4) {
            Text(label).font(.caption2).foregroundColor(.bkBorder)
            Text(value).font(.caption).foregroundColor(.bkSecondary)
        }
    }
}

struct MarkdownReportSheet: View {
    let title: String
    let markdown: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(title).font(.headline).foregroundColor(.bkPrimary)
                Spacer()
                Button("Copy") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(markdown, forType: .string)
                }
                .foregroundColor(.bkSecondary)
                Button { dismiss() } label: {
                    Image(systemName: "xmark").foregroundColor(.bkSecondary)
                }
                .buttonStyle(.plain)
            }
            .padding(16)
            .background(Color.bkSurface)

            Divider().background(Color.bkBorder)

            ScrollView {
                Text(markdown)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundColor(.bkPrimary)
                    .textSelection(.enabled)
                    .padding(16)
            }
        }
        .frame(minWidth: 600, minHeight: 500)
        .background(Color.bkBackground)
        .preferredColorScheme(.dark)
    }
}
