import SwiftUI

struct CommitIntelligenceView: View {
    @EnvironmentObject var appState: AppState
    @State private var mode: Mode = .live
    @State private var noteToSelect: Int64?

    enum Mode: String, CaseIterable, Identifiable {
        case live  = "Live Commits"
        case notes = "Notes"
        var id: String { rawValue }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Picker("", selection: $mode) {
                    ForEach(Mode.allCases) { m in Text(m.rawValue).tag(m) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 240)
                Spacer()
                if mode == .live { SyncStatusView() }
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(Color.bkSurface)
            .overlay(Rectangle().frame(height: 1).foregroundColor(.bkBorder), alignment: .bottom)

            switch mode {
            case .live:
                LiveCommitsView { noteID in
                    noteToSelect = noteID
                    mode = .notes
                }
            case .notes:
                RecordListView(module: .commitIntelligence, selecting: noteToSelect)
            }
        }
        .navigationTitle("Commit Intelligence")
    }
}

private struct LiveCommitsView: View {
    @EnvironmentObject var appState: AppState
    let onNoteCreated: (Int64) -> Void

    @State private var selectedID: Int64?
    @State private var searchText = ""
    @State private var repoFilter: Int64?
    @State private var noteError: String?

    private var filtered: [AppCommit] {
        appState.commits
            .filter { repoFilter == nil || $0.repoID == repoFilter }
            .filter {
                searchText.isEmpty ||
                $0.message.localizedCaseInsensitiveContains(searchText) ||
                $0.author.localizedCaseInsensitiveContains(searchText) ||
                $0.sha.localizedCaseInsensitiveContains(searchText) ||
                $0.repoFullName.localizedCaseInsensitiveContains(searchText)
            }
    }

    private var selectedCommit: AppCommit? {
        appState.commits.first { $0.id == selectedID }
    }

    var body: some View {
        HSplitView {
            listPanel.frame(minWidth: 300, maxWidth: 400)
            detailPanel
        }
        .background(Color.bkBackground)
    }

    private var listPanel: some View {
        VStack(spacing: 0) {
            SearchBar(text: $searchText)
                .padding(.horizontal, 8).padding(.vertical, 6)

            HStack {
                Picker("", selection: $repoFilter) {
                    Text("All repositories").tag(Int64?.none)
                    ForEach(appState.repositories) { repo in
                        Text(repo.fullName).tag(Int64?.some(repo.id))
                    }
                }
                .labelsHidden()
                Spacer()
                Text("\(filtered.count)").font(.caption).foregroundColor(.bkSecondary)
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 6)

            Divider().background(Color.bkBorder)

            if filtered.isEmpty {
                Spacer()
                Text(emptyText)
                    .font(.caption).foregroundColor(.bkSecondary)
                    .multilineTextAlignment(.center)
                    .padding(16)
                Spacer()
            } else {
                List(filtered, selection: $selectedID) { commit in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(commit.title)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.bkPrimary)
                            .lineLimit(1)
                        HStack(spacing: 6) {
                            Text(commit.shortSHA)
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(.bkSecondary)
                            Text(commit.repoFullName)
                                .font(.caption2).foregroundColor(.bkSecondary).lineLimit(1)
                            Spacer()
                            if let date = commit.committedDate {
                                Text(date.formatted(.relative(presentation: .named)))
                                    .font(.caption2).foregroundColor(.bkSecondary)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
                .listStyle(.plain)
                .background(Color.bkBackground)
            }
        }
    }

    private var emptyText: String {
        if appState.repositories.isEmpty {
            return "Add repositories in Repository Registry to see their commits here."
        }
        if appState.commits.isEmpty {
            return appState.isFetchingReleases
                ? "Checking for commits…"
                : "No commits found yet. Press ⌘R to check. Private GitLab projects need a token in Settings."
        }
        return "No commits match."
    }

    @ViewBuilder
    private var detailPanel: some View {
        if let commit = selectedCommit {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(commit.title)
                                .font(.title3.weight(.semibold))
                                .foregroundColor(.bkPrimary)
                                .textSelection(.enabled)
                            Text(commit.repoFullName)
                                .font(.caption).foregroundColor(.bkSecondary)
                        }
                        Spacer()
                        if let url = URL(string: commit.htmlURL), !commit.htmlURL.isEmpty {
                            Link(destination: url) {
                                Label("Open on \(hostName(forLink: commit.htmlURL))", systemImage: "arrow.up.right.square")
                                    .font(.caption)
                            }
                            .foregroundColor(.bkSecondary)
                        }
                    }

                    HStack(spacing: 20) {
                        infoChip("Commit", commit.shortSHA)
                        infoChip("Author", commit.author.isEmpty ? "unknown" : commit.author)
                        infoChip("Date", commit.committedDate.map { $0.formatted(date: .abbreviated, time: .shortened) } ?? "unknown")
                    }

                    Divider().background(Color.bkBorder)
                    SectionLabel("Message")
                    Text(commit.message)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundColor(.bkPrimary)
                        .textSelection(.enabled)

                    Divider().background(Color.bkBorder)
                    HStack {
                        Button {
                            createNote(from: commit)
                        } label: {
                            Label("Create Note from Commit", systemImage: "square.and.pencil")
                        }
                        if let noteError {
                            Text(noteError).font(.caption).foregroundColor(.red)
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Color.bkBackground)
        } else {
            VStack {
                Image(systemName: "arrow.triangle.branch")
                    .font(.system(size: 48)).foregroundColor(.bkBorder)
                Text("Select a commit").foregroundColor(.bkSecondary).padding(.top, 8)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.bkBackground)
        }
    }

    private func createNote(from commit: AppCommit) {
        var record = Record.empty(module: .commitIntelligence, workspace: appState.workspace)
        record.title = commit.title
        record.body = "\(commit.repoFullName) \(commit.shortSHA)\n\n\(commit.message)"
        record.evidenceURL = commit.htmlURL.isEmpty ? nil : commit.htmlURL
        do {
            let created = try appState.createRecord(record)
            noteError = nil
            onNoteCreated(created.id)
        } catch {
            noteError = error.localizedDescription
        }
    }

    private func infoChip(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption2).foregroundColor(.bkSecondary)
            Text(value).font(.caption.weight(.semibold)).foregroundColor(.bkPrimary)
                .textSelection(.enabled)
        }
    }
}
