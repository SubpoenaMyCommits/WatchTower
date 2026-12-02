import SwiftUI

// Generic record list + detail used by most of the 15 modules.

struct RecordListView: View {
    @EnvironmentObject var appState: AppState
    let module: Module

    @State private var selectedRecord: Record?
    @State private var showingNew = false
    @State private var searchText = ""
    @State private var statusFilter: RecordStatus? = nil

    var filtered: [Record] {
        appState.records
            .filter { $0.module == module }
            .filter { statusFilter == nil || $0.status == statusFilter }
            .filter { searchText.isEmpty || $0.title.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        HSplitView {
            listPanel
                .frame(minWidth: 260, maxWidth: 360)
            if let record = selectedRecord {
                RecordDetailView(record: record) { updated in
                    try appState.updateRecord(updated)
                    selectedRecord = updated
                }
            } else {
                emptyDetail
            }
        }
        .background(Color.bkBackground)
        .sheet(isPresented: $showingNew) {
            NewRecordSheet(module: module) { r in
                selectedRecord = try appState.createRecord(r)
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { showingNew = true } label: {
                    Label("New", systemImage: "plus")
                }
            }
        }
    }

    private var listPanel: some View {
        VStack(spacing: 0) {
            SearchBar(text: $searchText)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)

            HStack(spacing: 4) {
                Text("Status:").font(.caption).foregroundColor(.bkSecondary)
                Picker("", selection: $statusFilter) {
                    Text("All").tag(RecordStatus?.none)
                    ForEach(RecordStatus.allCases) { s in
                        Text(s.label).tag(RecordStatus?.some(s))
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 120)
                Spacer()
                Text("\(filtered.count)").font(.caption).foregroundColor(.bkSecondary)
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 4)

            Divider().background(Color.bkBorder)

            List(filtered, id: \.id, selection: $selectedRecord) { record in
                RecordRowView(record: record)
                    .tag(record)
            }
            .listStyle(.plain)
            .background(Color.bkBackground)
        }
    }

    private var emptyDetail: some View {
        VStack {
            Image(systemName: module.systemImage)
                .font(.system(size: 48))
                .foregroundColor(.bkBorder)
            Text("Select a record")
                .foregroundColor(.bkSecondary)
                .padding(.top, 8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.bkBackground)
    }
}

// MARK: - Row

struct RecordRowView: View {
    let record: Record

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(record.title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.bkPrimary)
                    .lineLimit(1)
                Spacer()
                if record.isVerified {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.caption)
                        .foregroundColor(.bkSecondary)
                }
            }
            HStack(spacing: 6) {
                Text(record.status.label)
                    .font(.caption)
                    .foregroundColor(statusColor(record.status))
                if record.priority > 0 {
                    Text(record.priority > 1 ? "Critical" : "High")
                        .font(.caption)
                        .foregroundColor(.bkSecondary)
                }
                Spacer()
                Text(record.updatedAt, style: .relative)
                    .font(.caption2)
                    .foregroundColor(.bkBorder)
            }
        }
        .padding(.vertical, 4)
    }

    private func statusColor(_ status: RecordStatus) -> Color {
        switch status {
        case .open:       return .bkPrimary
        case .inProgress: return .bkSecondary
        case .resolved:   return .bkSecondary
        case .closed:     return .bkBorder
        case .blocked:    return .bkPrimary
        }
    }
}

// MARK: - Detail

struct RecordDetailView: View {
    @State var record: Record
    let onSave: (Record) throws -> Void

    @State private var editTitle = ""
    @State private var editBody = ""
    @State private var editStatus: RecordStatus = .open
    @State private var editPriority = 0
    @State private var editEvidenceURL = ""
    @State private var editReviewNote = ""
    @State private var editVersionTag = ""
    @State private var editVerified = false
    @State private var saveError: String?
    @State private var isDirty = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Title
                VStack(alignment: .leading, spacing: 4) {
                    Label("Title", systemImage: "text.alignleft").font(.caption).foregroundColor(.bkSecondary)
                    TextField("Title", text: $editTitle)
                        .textFieldStyle(.plain)
                        .font(.title3.weight(.semibold))
                        .foregroundColor(.bkPrimary)
                        .onChange(of: editTitle) { _ in isDirty = true }
                }

                // Status + Priority row
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Label("Status", systemImage: "circle").font(.caption).foregroundColor(.bkSecondary)
                        Picker("", selection: $editStatus) {
                            ForEach(RecordStatus.allCases) { s in Text(s.label).tag(s) }
                        }
                        .labelsHidden()
                        .onChange(of: editStatus) { _ in isDirty = true }
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Label("Priority", systemImage: "exclamationmark").font(.caption).foregroundColor(.bkSecondary)
                        Picker("", selection: $editPriority) {
                            Text("Normal").tag(0)
                            Text("High").tag(1)
                            Text("Critical").tag(2)
                        }
                        .labelsHidden()
                        .onChange(of: editPriority) { _ in isDirty = true }
                    }
                }

                // Body
                VStack(alignment: .leading, spacing: 4) {
                    Label("Notes", systemImage: "note.text").font(.caption).foregroundColor(.bkSecondary)
                    TextEditor(text: $editBody)
                        .font(.system(size: 13))
                        .foregroundColor(.bkPrimary)
                        .frame(minHeight: 100)
                        .background(Color.bkSurface)
                        .cornerRadius(6)
                        .onChange(of: editBody) { _ in isDirty = true }
                }

                // Evidence URL
                VStack(alignment: .leading, spacing: 4) {
                    Label("Evidence URL (HTTPS required for verification)", systemImage: "link")
                        .font(.caption).foregroundColor(.bkSecondary)
                    TextField("https://…", text: $editEvidenceURL)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .foregroundColor(.bkPrimary)
                        .onChange(of: editEvidenceURL) { _ in isDirty = true }
                }

                // Review note
                VStack(alignment: .leading, spacing: 4) {
                    Label("Review Note", systemImage: "square.and.pencil").font(.caption).foregroundColor(.bkSecondary)
                    TextField("Optional review note…", text: $editReviewNote)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .foregroundColor(.bkPrimary)
                        .onChange(of: editReviewNote) { _ in isDirty = true }
                }

                // Version tag
                VStack(alignment: .leading, spacing: 4) {
                    Label("Version Tag", systemImage: "tag").font(.caption).foregroundColor(.bkSecondary)
                    TextField("e.g. v1.2.3", text: $editVersionTag)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .foregroundColor(.bkPrimary)
                        .onChange(of: editVersionTag) { _ in isDirty = true }
                }

                // Verified toggle
                Toggle(isOn: $editVerified) {
                    Label("Verified", systemImage: "checkmark.seal")
                        .font(.system(size: 13))
                        .foregroundColor(.bkPrimary)
                }
                .onChange(of: editVerified) { _ in isDirty = true }

                // Error + Save
                if let err = saveError {
                    Text(err)
                        .font(.caption)
                        .foregroundColor(.red)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.bkSurface)
                        .cornerRadius(4)
                }

                HStack {
                    Spacer()
                    Button("Revert") { populateFields() }
                        .foregroundColor(.bkSecondary)
                        .disabled(!isDirty)
                    Button("Save") { save() }
                        .disabled(!isDirty)
                        .buttonStyle(.borderedProminent)
                }

                // Metadata
                HStack(spacing: 16) {
                    metaField("Created", record.createdAt.formatted(date: .abbreviated, time: .shortened))
                    metaField("Updated", record.updatedAt.formatted(date: .abbreviated, time: .shortened))
                    metaField("ID", "#\(record.id)")
                }
            }
            .padding(20)
        }
        .background(Color.bkBackground)
        .onAppear { populateFields() }
    }

    private func save() {
        var updated = record
        updated.title       = editTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.body        = editBody
        updated.status      = editStatus
        updated.priority    = editPriority
        updated.evidenceURL = editEvidenceURL.isEmpty ? nil : editEvidenceURL
        updated.reviewNote  = editReviewNote.isEmpty ? nil : editReviewNote
        updated.versionTag  = editVersionTag.isEmpty ? nil : editVersionTag
        updated.isVerified  = editVerified

        do {
            try onSave(updated)
            record = updated
            saveError = nil
            isDirty = false
        } catch {
            // Draft preserved in fields — the error is shown and nothing is lost
            saveError = error.localizedDescription
        }
    }

    private func populateFields() {
        editTitle       = record.title
        editBody        = record.body
        editStatus      = record.status
        editPriority    = record.priority
        editEvidenceURL = record.evidenceURL ?? ""
        editReviewNote  = record.reviewNote ?? ""
        editVersionTag  = record.versionTag ?? ""
        editVerified    = record.isVerified
        saveError       = nil
        isDirty         = false
    }

    private func metaField(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption2).foregroundColor(.bkBorder)
            Text(value).font(.caption).foregroundColor(.bkSecondary)
        }
    }
}

// MARK: - New Record Sheet

struct NewRecordSheet: View {
    let module: Module
    let onCreate: (Record) throws -> Void

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var appState: AppState

    @State private var title = ""
    @State private var body_ = ""
    @State private var status: RecordStatus = .open
    @State private var priority = 0
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("New \(module.displayName) Record")
                .font(.headline)
                .foregroundColor(.bkPrimary)

            TextField("Title", text: $title)
                .textFieldStyle(.plain)
                .foregroundColor(.bkPrimary)

            TextEditor(text: $body_)
                .frame(height: 80)
                .background(Color.bkSurface)
                .cornerRadius(6)
                .foregroundColor(.bkPrimary)

            HStack {
                Picker("Status", selection: $status) {
                    ForEach(RecordStatus.allCases) { s in Text(s.label).tag(s) }
                }
                Picker("Priority", selection: $priority) {
                    Text("Normal").tag(0)
                    Text("High").tag(1)
                    Text("Critical").tag(2)
                }
            }

            if let err = error {
                Text(err).font(.caption).foregroundColor(.red)
            }

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                Button("Create") { create() }
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(24)
        .frame(minWidth: 400)
        .background(Color.bkSurface)
        .preferredColorScheme(.dark)
    }

    private func create() {
        let r = Record.empty(module: module, workspace: appState.workspace)
        var r2 = r
        r2.title    = title.trimmingCharacters(in: .whitespaces)
        // Note: Record.body is the stored body field; use a local approach
        do {
            _ = try onCreate(r2)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}

// MARK: - Search bar helper

struct SearchBar: View {
    @Binding var text: String

    var body: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.bkBorder)
            TextField("Search…", text: $text)
                .textFieldStyle(.plain)
                .foregroundColor(.bkPrimary)
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.bkBorder)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .background(Color.bkSurface)
        .cornerRadius(6)
    }
}
