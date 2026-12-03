import SwiftUI

struct RepositoryRegistryView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedID: Int64?
    @State private var showingAdd = false
    @State private var pendingRemoval: Repository?

    private var selectedRepo: Repository? {
        appState.repositories.first { $0.id == selectedID }
    }

    var body: some View {
        HSplitView {
            listPanel.frame(minWidth: 240, maxWidth: 320)
            detailPanel
        }
        .background(Color.bkBackground)
        .navigationTitle("Repository Registry")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { showingAdd = true } label: {
                    Label("Add Repository", systemImage: "plus")
                }
                .help("Add repository (⌘N)")
            }
        }
        .sheet(isPresented: $showingAdd) {
            AddRepositorySheet(hasGitLabToken: appState.hasGitLabToken) { host, owner, repo, description in
                selectedID = try appState.addRepository(host: host, owner: owner, repo: repo, description: description).id
            }
        }
        .confirmationDialog(
            "Remove \(pendingRemoval?.fullName ?? "")?",
            isPresented: Binding(
                get: { pendingRemoval != nil },
                set: { if !$0 { pendingRemoval = nil } }
            ),
            presenting: pendingRemoval
        ) { repo in
            Button("Remove", role: .destructive) {
                if selectedID == repo.id { selectedID = nil }
                appState.removeRepository(repo)
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Its fetched releases and commits are removed too. Your records are kept.")
        }
        .onReceive(NotificationCenter.default.publisher(for: .wtNewItem)) { _ in
            showingAdd = true
        }
    }

    private var listPanel: some View {
        VStack(spacing: 0) {
            if appState.repositories.isEmpty {
                Spacer()
                VStack(spacing: 8) {
                    Image(systemName: "externaldrive.connected.to.line.below")
                        .font(.system(size: 32)).foregroundColor(.bkBorder)
                    Text("No repositories in the \(appState.workspace.displayName) workspace yet.")
                        .font(.caption).foregroundColor(.bkSecondary).multilineTextAlignment(.center)
                    Button("Add Repository") { showingAdd = true }
                }
                .padding(16)
                Spacer()
            } else {
                List(appState.repositories, selection: $selectedID) { repo in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(repo.fullName)
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            .foregroundColor(.bkPrimary)
                            .lineLimit(1)
                        if !repo.description.isEmpty {
                            Text(repo.description)
                                .font(.caption).foregroundColor(.bkSecondary).lineLimit(1)
                        }
                        HStack(spacing: 6) {
                            TagBadge(repo.host.displayName)
                            let count = releaseCount(for: repo)
                            Text("\(count) release\(count == 1 ? "" : "s")")
                                .font(.caption2).foregroundColor(.bkSecondary)
                        }
                    }
                    .padding(.vertical, 4)
                    .contextMenu {
                        Button("Fetch Now") { appState.fetchReleasesForRepository(repo) }
                        Divider()
                        Button("Remove…", role: .destructive) { pendingRemoval = repo }
                    }
                }
                .listStyle(.plain)
                .background(Color.bkBackground)
            }
        }
    }

    @ViewBuilder
    private var detailPanel: some View {
        if let repo = selectedRepo {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(repo.fullName)
                                .font(.title2.bold().monospaced()).foregroundColor(.bkPrimary)
                                .textSelection(.enabled)
                            if !repo.description.isEmpty {
                                Text(repo.description).font(.subheadline).foregroundColor(.bkSecondary)
                            }
                            Text("\(repo.host.displayName) · \(repo.workspace.displayName)")
                                .font(.caption).foregroundColor(.bkSecondary)
                        }
                        Spacer()
                        if let url = URL(string: repo.htmlURL) {
                            Link(destination: url) {
                                Label("Open on \(repo.host.displayName)", systemImage: "arrow.up.right.square")
                                    .font(.caption)
                            }
                            .foregroundColor(.bkSecondary)
                        }
                    }

                    HStack(spacing: 12) {
                        Button {
                            appState.fetchReleasesForRepository(repo)
                        } label: {
                            Label("Fetch Now", systemImage: "arrow.clockwise")
                        }
                        .disabled(appState.isFetchingReleases)

                        if appState.isFetchingReleases {
                            ProgressView().controlSize(.small)
                        } else if let fetched = repo.lastFetchedAt {
                            Text("Checked \(fetched.formatted(.relative(presentation: .named)))")
                                .font(.caption).foregroundColor(.bkSecondary)
                        } else {
                            Text("Not fetched yet").font(.caption).foregroundColor(.bkSecondary)
                        }
                    }

                    if let err = appState.fetchError {
                        Text(err).font(.caption).foregroundColor(.red)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    let repoReleases = appState.releases.filter { $0.repoID == repo.id }
                    SectionLabel("\(repoReleases.count) releases")
                    if repoReleases.isEmpty {
                        Text("No releases found for this repository.")
                            .font(.caption).foregroundColor(.bkSecondary)
                    } else {
                        ForEach(repoReleases.prefix(10)) { rel in
                            HStack {
                                Text(rel.tagName)
                                    .font(.system(size: 12, design: .monospaced)).foregroundColor(.bkPrimary)
                                if rel.isPrerelease { TagBadge("pre") }
                                Spacer()
                                Text(rel.age).font(.caption2).foregroundColor(.bkSecondary)
                            }
                            Divider().background(Color.bkBorder)
                        }
                    }

                    let repoCommits = appState.commits.filter { $0.repoID == repo.id }
                    if !repoCommits.isEmpty {
                        SectionLabel("Latest commits")
                        ForEach(repoCommits.prefix(5)) { commit in
                            HStack {
                                Text(commit.shortSHA)
                                    .font(.system(size: 11, design: .monospaced)).foregroundColor(.bkSecondary)
                                Text(commit.title)
                                    .font(.system(size: 12)).foregroundColor(.bkPrimary).lineLimit(1)
                                Spacer()
                            }
                            Divider().background(Color.bkBorder)
                        }
                    }

                    Button(role: .destructive) {
                        pendingRemoval = repo
                    } label: {
                        Label("Remove Repository…", systemImage: "trash")
                    }
                }
                .padding(24)
            }
            .background(Color.bkBackground)
        } else {
            VStack {
                Image(systemName: "externaldrive.connected.to.line.below")
                    .font(.system(size: 48)).foregroundColor(.bkBorder)
                Text("Select a repository").foregroundColor(.bkSecondary).padding(.top, 8)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.bkBackground)
        }
    }

    private func releaseCount(for repo: Repository) -> Int {
        appState.releases.filter { $0.repoID == repo.id }.count
    }
}

struct AddRepositorySheet: View {
    let hasGitLabToken: Bool
    let onAdd: (RepositoryHost, String, String, String) throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var host: RepositoryHost = .gitlab
    @State private var owner = ""
    @State private var repo = ""
    @State private var description = ""
    @State private var error: String?
    @State private var checkResult: RepositoryCheckResult?
    @State private var isChecking = false

    private let suggestions: [(host: RepositoryHost, owner: String, label: String)] = [
        (.gitlab, "notoryx1",     "NOTORYX"),
        (.github, "meshtastic",   "Meshtastic"),
        (.github, "meshcore-dev", "MeshCore"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Add Repository")
                .font(.headline).foregroundColor(.bkPrimary)

            Picker("Host", selection: $host) {
                ForEach(RepositoryHost.allCases) { h in
                    Text(h.displayName).tag(h)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 200)

            VStack(alignment: .leading, spacing: 4) {
                Text("Quick fill").font(.caption).foregroundColor(.bkSecondary)
                HStack(spacing: 8) {
                    ForEach(suggestions, id: \.owner) { src in
                        Button("\(src.label) (\(src.host.displayName))") {
                            host = src.host
                            owner = src.owner
                        }
                        .font(.caption)
                    }
                }
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(host == .gitlab ? "Group or user" : "Owner")
                        .font(.caption).foregroundColor(.bkSecondary)
                    TextField(host == .gitlab ? "e.g. notoryx1" : "e.g. meshtastic", text: $owner)
                        .textFieldStyle(.roundedBorder).frame(width: 180)
                }
                Text("/").font(.title2).foregroundColor(.bkBorder)
                VStack(alignment: .leading, spacing: 4) {
                    Text(host == .gitlab ? "Project" : "Repository")
                        .font(.caption).foregroundColor(.bkSecondary)
                    TextField("e.g. firmware", text: $repo)
                        .textFieldStyle(.roundedBorder).frame(width: 220)
                }
            }
            Text("Tip: paste a full GitHub or GitLab link into the first box.")
                .font(.caption2).foregroundColor(.bkSecondary)

            VStack(alignment: .leading, spacing: 4) {
                Text("Description (optional)").font(.caption).foregroundColor(.bkSecondary)
                TextField("Short description…", text: $description)
                    .textFieldStyle(.roundedBorder)
            }

            HStack(spacing: 8) {
                Button("Check") { check() }
                    .disabled(owner.isEmpty || repo.isEmpty || isChecking)
                if isChecking {
                    ProgressView().controlSize(.small)
                } else if let result = checkResult {
                    Text(checkLabel(result)).font(.caption).foregroundColor(.bkSecondary)
                }
            }

            if let err = error {
                Text(err).font(.caption).foregroundColor(.red)
            }

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Add") { add() }
                    .disabled(owner.isEmpty || repo.isEmpty)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(minWidth: 500)
        .background(Color.bkSurface)
        .preferredColorScheme(.dark)
        .onChange(of: owner) { value in
            if let parsed = Repository.parse(urlString: value) {
                host = parsed.host
                owner = parsed.owner
                repo = parsed.repo
            }
            checkResult = nil
        }
        .onChange(of: repo) { _ in checkResult = nil }
        .onChange(of: host) { _ in checkResult = nil }
    }

    private func check() {
        isChecking = true
        checkResult = nil
        let (host, owner, repo) = (host, owner, repo)
        Task { @MainActor in
            let token = KeychainService.loadGitLabToken()
            let result = await RepositoryService.check(host: host, owner: owner, repo: repo, gitLabToken: token)
            checkResult = result
            isChecking = false
        }
    }

    private func add() {
        do {
            try onAdd(host, owner, repo, description)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func checkLabel(_ r: RepositoryCheckResult) -> String {
        switch r {
        case .accessible:
            return "✓ Found"
        case .notFound:
            return host == .gitlab && !hasGitLabToken
                ? "Not found. Private projects need a token in Settings (⌘,)."
                : "Not found, or it is private."
        case .forbidden:
            return "Access refused."
        case .invalid:
            return "That name is not valid."
        case .unknown:
            return "Could not check. Is the network up?"
        }
    }
}
