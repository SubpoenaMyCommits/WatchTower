import SwiftUI

// Generic record list + detail used by most of the 15 modules.

struct RecordListView: View {
    @EnvironmentObject var appState: AppState
    let module: Module

    @State private var selectedID: Int64?
    @State private var showingNew = false
    @State private var pendingDelete: Record?

    init(module: Module, selecting recordID: Int64? = nil) {
        self.module = module
        _selectedID = State(initialValue: recordID)
    }

    @State private var searchText = ""
    @State private var statusFilter: RecordStatus? = nil

    var filtered: [Record] {
        appState.records
            .filter { $0.module == module }
            .filter { statusFilter == nil || $0.status == statusFilter }
            .filter {
                searchText.isEmpty ||
                $0.title.localizedCaseInsensitiveContains(searchText) ||
                $0.body.localizedCaseInsensitiveContains(searchText)
            }
    }

    private var selectedRecord: Record? {
        guard let selectedID else { return nil }
        return appState.records.first { $0.id == selectedID && $0.module == module }
    }

    var body: some View {
        HSplitView {
            listPanel
                .frame(minWidth: 260, maxWidth: 360)
            if let record = selectedRecord {
                RecordDetailView(
                    record: record,
                    onSave: { try appState.updateRecord($0) },
                    onDelete: { pendingDelete = record }
                )
                .id(record.id)
            } else {
                emptyDetail
            }
        }
        .background(Color.bkBackground)
        .sheet(isPresented: $showingNew) {
            NewRecordSheet(module: module, workspace: appState.workspace) { r in
                selectedID = try appState.createRecord(r).id
            }
        }
        .confirmationDialog(
            "Delete \"\(pendingDelete?.title ?? "")\"?",
            isPresented: Binding(
                get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } }
            ),
            presenting: pendingDelete
        ) { record in
            Button("Delete", role: .destructive) {
                if selectedID == record.id { selectedID = nil }
                appState.deleteRecord(record)
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("This cannot be undone.")
        }
        .onReceive(NotificationCenter.default.publisher(for: .wtNewItem)) { _ in
            showingNew = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .wtDeleteRecord)) { _ in
            pendingDelete = selectedRecord
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { showingNew = true } label: {
                    Label("New", systemImage: "plus")
                }
                .help("New record (⌘N)")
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

            if filtered.isEmpty {
                Spacer()
                VStack(spacing: 8) {
                    Text(searchText.isEmpty && statusFilter == nil ? "No records yet." : "No records match.")
                        .font(.caption).foregroundColor(.bkSecondary)
                    if searchText.isEmpty && statusFilter == nil {
                        Button("New Record") { showingNew = true }
                    }
                }
                Spacer()
            } else {
                List(filtered, selection: $selectedID) { record in
                    RecordRowView(record: record)
                        .contextMenu {
                            Menu("Set Status") {
                                ForEach(RecordStatus.allCases) { status in
                                    Button(status.label) { setStatus(status, for: record) }
                                        .disabled(record.status == status)
                                }
                            }
                            Divider()
                            Button("Delete…", role: .destructive) { pendingDelete = record }
                        }
                }
                .listStyle(.plain)
                .background(Color.bkBackground)
            }
        }
    }

    private func setStatus(_ status: RecordStatus, for record: Record) {
        var updated = record
        updated.status = status
        try? appState.updateRecord(updated)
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
    let record: Record
    let onSave: (Record) throws -> Void
    let onDelete: () -> Void

    // The saved values the fields are compared against.
    @State private var baseline: Record?

    @State private var editTitle = ""
    @State private var editBody = ""
    @State private var editStatus: RecordStatus = .open
    @State private var editPriority = 0
    @State private var editEvidenceURL = ""
    @State private var editReviewNote = ""
    @State private var editVersionTag = ""
    @State private var editVerified = false
    @State private var saveError: String?

    private var isDirty: Bool {
        guard let baseline else { return false }
        return !fieldsMatch(baseline)
    }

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
                }

                // Status + Priority row
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Label("Status", systemImage: "circle").font(.caption).foregroundColor(.bkSecondary)
                        Picker("", selection: $editStatus) {
                            ForEach(RecordStatus.allCases) { s in Text(s.label).tag(s) }
                        }
                        .labelsHidden()
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Label("Priority", systemImage: "exclamationmark").font(.caption).foregroundColor(.bkSecondary)
                        Picker("", selection: $editPriority) {
                            Text("Normal").tag(0)
                            Text("High").tag(1)
                            Text("Critical").tag(2)
                        }
                        .labelsHidden()
                    }
                }

                // Body
                VStack(alignment: .leading, spacing: 4) {
                    Label("Notes", systemImage: "note.text").font(.caption).foregroundColor(.bkSecondary)
                    TextEditor(text: $editBody)
                        .font(.system(size: 13))
                        .foregroundColor(.bkPrimary)
                        .frame(minHeight: 100)
                        .scrollContentBackground(.hidden)
                        .padding(4)
                        .background(Color.bkSurface)
                        .cornerRadius(6)
                }

                // Evidence URL
                VStack(alignment: .leading, spacing: 4) {
                    Label("Evidence URL (HTTPS required for verification)", systemImage: "link")
                        .font(.caption).foregroundColor(.bkSecondary)
                    TextField("https://…", text: $editEvidenceURL)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .foregroundColor(.bkPrimary)
                }

                // Review note
                VStack(alignment: .leading, spacing: 4) {
                    Label("Review Note", systemImage: "square.and.pencil").font(.caption).foregroundColor(.bkSecondary)
                    TextField("Optional review note…", text: $editReviewNote)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .foregroundColor(.bkPrimary)
                }

                // Version tag
                VStack(alignment: .leading, spacing: 4) {
                    Label("Version Tag", systemImage: "tag").font(.caption).foregroundColor(.bkSecondary)
                    TextField("e.g. v1.2.3", text: $editVersionTag)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .foregroundColor(.bkPrimary)
                }

                // Verified toggle
                Toggle(isOn: $editVerified) {
                    Label("Verified", systemImage: "checkmark.seal")
                        .font(.system(size: 13))
                        .foregroundColor(.bkPrimary)
                }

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
                    Button(role: .destructive) { onDelete() } label: {
                        Label("Delete", systemImage: "trash")
                    }
                    .help("Delete record (⌘⌫)")
                    Spacer()
                    Button("Revert") { populateFields(from: baseline ?? record) }
                        .foregroundColor(.bkSecondary)
                        .disabled(!isDirty)
                    // A disabled prominent button still looks active, so it is only prominent when there is something to save.
                    if isDirty {
                        Button("Save") { save() }
                            .buttonStyle(.borderedProminent)
                            .help("Save record (⌘S)")
                    } else {
                        Button("Save") {}
                            .disabled(true)
                    }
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
        .onAppear { populateFields(from: record) }
        .onChange(of: record) { newRecord in
            // Take changes made elsewhere unless there are unsaved edits here.
            if !isDirty { populateFields(from: newRecord) }
        }
        .onReceive(NotificationCenter.default.publisher(for: .wtSaveRecord)) { _ in
            if isDirty { save() }
        }
    }

    private func fieldsMatch(_ r: Record) -> Bool {
        editTitle == r.title &&
        editBody == r.body &&
        editStatus == r.status &&
        editPriority == r.priority &&
        editEvidenceURL == (r.evidenceURL ?? "") &&
        editReviewNote == (r.reviewNote ?? "") &&
        editVersionTag == (r.versionTag ?? "") &&
        editVerified == r.isVerified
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

        guard !updated.title.isEmpty else {
            saveError = "A title is required."
            return
        }

        do {
            try onSave(updated)
            saveError = nil
            populateFields(from: updated)
        } catch {
            // Draft preserved in fields — the error is shown and nothing is lost
            saveError = error.localizedDescription
        }
    }

    private func populateFields(from r: Record) {
        editTitle       = r.title
        editBody        = r.body
        editStatus      = r.status
        editPriority    = r.priority
        editEvidenceURL = r.evidenceURL ?? ""
        editReviewNote  = r.reviewNote ?? ""
        editVersionTag  = r.versionTag ?? ""
        editVerified    = r.isVerified
        saveError       = nil
        baseline        = r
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
    let workspace: Workspace
    let onCreate: (Record) throws -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var notes = ""
    @State private var status: RecordStatus = .open
    @State private var priority = 0
    @State private var error: String?
    @FocusState private var titleFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("New \(module.displayName) Record")
                .font(.headline)
                .foregroundColor(.bkPrimary)

            VStack(alignment: .leading, spacing: 4) {
                Text("Title").font(.caption).foregroundColor(.bkSecondary)
                TextField("What is this about?", text: $title)
                    .textFieldStyle(.roundedBorder)
                    .focused($titleFocused)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Notes").font(.caption).foregroundColor(.bkSecondary)
                TextEditor(text: $notes)
                    .font(.system(size: 13))
                    .foregroundColor(.bkPrimary)
                    .frame(height: 100)
                    .scrollContentBackground(.hidden)
                    .padding(4)
                    .background(Color.bkBackground)
                    .cornerRadius(6)
            }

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
                    .keyboardShortcut(.cancelAction)
                Button("Create") { create() }
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(minWidth: 440)
        .background(Color.bkSurface)
        .preferredColorScheme(.dark)
        .onAppear { titleFocused = true }
    }

    private func create() {
        var record = Record.empty(module: module, workspace: workspace)
        record.title    = title.trimmingCharacters(in: .whitespaces)
        record.body     = notes
        record.status   = status
        record.priority = priority
        do {
            try onCreate(record)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}

// MARK: - Search bar helper

struct SearchBar: View {
    @Binding var text: String
    @FocusState private var focused: Bool

    var body: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.bkBorder)
            TextField("Search…", text: $text)
                .textFieldStyle(.plain)
                .foregroundColor(.bkPrimary)
                .focused($focused)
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
        .onReceive(NotificationCenter.default.publisher(for: .wtFocusSearch)) { _ in
            focused = true
        }
    }
}
