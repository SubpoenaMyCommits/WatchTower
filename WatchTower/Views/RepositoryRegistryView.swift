import SwiftUI

struct RepositoryRegistryView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedRepo: Repository?
    @State private var showingAdd = false
    @State private var fetchStatus: [Int64: String] = [:]

    private let suggestedSources: [(owner: String, label: String)] = [
        ("meshtastic",          "Meshtastic"),
        ("MeshCore-LLC",        "MeshCore"),
        ("SubpoenaMyCommits",   "NOTORYX (SubpoenaMyCommits)"),
    ]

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
            }
        }
        .sheet(isPresented: $showingAdd) {
            AddRepositorySheet(suggestedSources: suggestedSources) { owner, repo, description in
                try appState.addRepository(owner: owner, repo: repo, description: description)
            }
        }
    }

    private var listPanel: some View {
        VStack(spacing: 0) {
            if appState.repositories.isEmpty {
                Spacer()
                VStack(spacing: 8) {
                    Image(systemName: "externaldrive.connected.to.line.below")
                        .font(.system(size: 32)).foregroundColor(.bkBorder)
                    Text("No repositories registered.")
                        .font(.caption).foregroundColor(.bkSecondary).multilineTextAlignment(.center)
                    Button("Add Repository") { showingAdd = true }
                        .foregroundColor(.bkSecondary)
                }
                .padding(16)
                Spacer()
            } else {
                List(appState.repositories, id: \.id, selection: $selectedRepo) { repo in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(repo.fullName)
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            .foregroundColor(.bkPrimary)
                        if !repo.description.isEmpty {
                            Text(repo.description)
                                .font(.caption).foregroundColor(.bkSecondary).lineLimit(1)
                        }
                        let count = releaseCount(for: repo)
                        Text("\(count) release\(count == 1 ? "" : "s")")
                            .font(.caption2).foregroundColor(.bkBorder)
                    }
                    .padding(.vertical, 4)
                    .tag(repo)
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
                            if !repo.description.isEmpty {
                                Text(repo.description).font(.subheadline).foregroundColor(.bkSecondary)
                            }
                            Text(repo.workspace.displayName).font(.caption).foregroundColor(.bkBorder)
                        }
                        Spacer()
                        Link(destination: URL(string: repo.htmlURL)!) {
                            Label("GitHub", systemImage: "arrow.up.right.square").font(.caption)
                        }
                        .foregroundColor(.bkSecondary)
                    }

                    HStack(spacing: 16) {
                        Button {
                            appState.fetchReleasesForRepository(repo)
                            fetchStatus[repo.id] = "Fetching…"
                            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                fetchStatus[repo.id] = nil
                            }
                        } label: {
                            if appState.isFetchingReleases {
                                ProgressView().scaleEffect(0.7)
                            } else {
                                Label("Fetch Releases", systemImage: "arrow.clockwise")
                            }
                        }
                        .disabled(appState.isFetchingReleases)

                        if let status = fetchStatus[repo.id] {
                            Text(status).font(.caption).foregroundColor(.bkSecondary)
                        }
                        if let err = appState.fetchError {
                            Text(err).font(.caption).foregroundColor(.red).lineLimit(2)
                        }
                    }

                    // Releases for this repo
                    let repoReleases = appState.releases.filter { $0.repoID == repo.id }
                    if repoReleases.isEmpty {
                        Text("No releases fetched yet. Use Fetch Releases to retrieve them.")
                            .font(.caption).foregroundColor(.bkSecondary)
                    } else {
                        Text("\(repoReleases.count) RELEASES")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundColor(.bkBorder).tracking(2)
                        ForEach(repoReleases.prefix(10), id: \.id) { rel in
                            HStack {
                                Text(rel.tagName)
                                    .font(.system(size: 12, design: .monospaced)).foregroundColor(.bkPrimary)
                                if rel.isPrerelease {
                                    Text("pre").font(.system(size: 9)).foregroundColor(.bkBorder)
                                        .padding(.horizontal, 3)
                                        .overlay(RoundedRectangle(cornerRadius: 2).stroke(Color.bkBorder))
                                }
                                Spacer()
                                Text(rel.age).font(.caption2).foregroundColor(.bkBorder)
                            }
                            Divider().background(Color.bkBorder)
                        }
                    }

                    // Danger zone
                    Divider().background(Color.bkBorder)
                    Button(role: .destructive) {
                        appState.removeRepository(repo)
                        selectedRepo = nil
                    } label: {
                        Label("Remove Repository", systemImage: "trash")
                            .foregroundColor(.bkSecondary)
                    }
                    .buttonStyle(.plain)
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
    let suggestedSources: [(owner: String, label: String)]
    let onAdd: (String, String, String) throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var owner = ""
    @State private var repo = ""
    @State private var description = ""
    @State private var error: String?
    @State private var checkResult: RepositoryCheckResult?
    @State private var isChecking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Register Repository")
                .font(.headline).foregroundColor(.bkPrimary)

            VStack(alignment: .leading, spacing: 4) {
                Text("Suggested public sources").font(.caption).foregroundColor(.bkSecondary)
                HStack(spacing: 8) {
                    ForEach(suggestedSources, id: \.owner) { src in
                        Button(src.label) { owner = src.owner }
                            .font(.caption).foregroundColor(.bkSecondary)
                            .buttonStyle(.plain)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.bkBorder))
                    }
                }
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Owner").font(.caption).foregroundColor(.bkSecondary)
                    TextField("e.g. meshtastic", text: $owner)
                        .textFieldStyle(.roundedBorder).frame(width: 160)
                }
                Text("/").font(.title2).foregroundColor(.bkBorder)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Repository").font(.caption).foregroundColor(.bkSecondary)
                    TextField("e.g. Meshtastic-Android", text: $repo)
                        .textFieldStyle(.roundedBorder).frame(width: 220)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Description (optional)").font(.caption).foregroundColor(.bkSecondary)
                TextField("Short description…", text: $description)
                    .textFieldStyle(.roundedBorder)
            }

            HStack(spacing: 8) {
                Button("Check") { check() }
                    .disabled(owner.isEmpty || repo.isEmpty || isChecking)
                if isChecking {
                    ProgressView().scaleEffect(0.7)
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
                Button("Add") { add() }
                    .disabled(owner.isEmpty || repo.isEmpty)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(24)
        .frame(minWidth: 480)
        .background(Color.bkSurface)
        .preferredColorScheme(.dark)
    }

    private func check() {
        isChecking = true
        checkResult = nil
        Task {
            let result = await GitHubService.shared.checkRepository(owner: owner, repo: repo)
            await MainActor.run {
                checkResult = result
                isChecking = false
            }
        }
    }

    private func add() {
        do {
            try onAdd(owner, repo, description)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func checkLabel(_ r: RepositoryCheckResult) -> String {
        switch r {
        case .accessible: return "✓ Accessible"
        case .notFound:   return "Not found (may be private)"
        case .forbidden:  return "Forbidden"
        case .invalid:    return "Invalid URL"
        case .unknown:    return "Unknown"
        }
    }
}
