import SwiftUI

struct ReleaseRadarView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedID: Int64?
    @State private var searchText = ""
    @State private var repoFilter: Int64?
    @State private var stableOnly = false

    private var filtered: [AppRelease] {
        appState.releases
            .filter { repoFilter == nil || $0.repoID == repoFilter }
            .filter { !stableOnly || !$0.isPrerelease }
            .filter {
                searchText.isEmpty ||
                $0.repoFullName.localizedCaseInsensitiveContains(searchText) ||
                $0.tagName.localizedCaseInsensitiveContains(searchText) ||
                $0.name.localizedCaseInsensitiveContains(searchText)
            }
    }

    private var selectedRelease: AppRelease? {
        appState.releases.first { $0.id == selectedID }
    }

    var body: some View {
        HSplitView {
            listPanel
                .frame(minWidth: 280, maxWidth: 360)
            detailPanel
        }
        .background(Color.bkBackground)
        .navigationTitle("Release Radar")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    appState.refreshAll()
                } label: {
                    Label("Refresh All", systemImage: "arrow.clockwise")
                }
                .disabled(appState.isFetchingReleases || appState.repositories.isEmpty)
                .help("Refresh all repositories (⌘R)")
            }
        }
    }

    private var listPanel: some View {
        VStack(spacing: 0) {
            SearchBar(text: $searchText)
                .padding(.horizontal, 8).padding(.vertical, 6)

            HStack(spacing: 8) {
                Picker("", selection: $repoFilter) {
                    Text("All repositories").tag(Int64?.none)
                    ForEach(appState.repositories) { repo in
                        Text(repo.fullName).tag(Int64?.some(repo.id))
                    }
                }
                .labelsHidden()
                Toggle("Stable only", isOn: $stableOnly)
                    .toggleStyle(.checkbox)
                    .font(.caption)
                    .fixedSize()
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 6)

            Divider().background(Color.bkBorder)

            if let err = appState.fetchError {
                Text(err)
                    .font(.caption).foregroundColor(.red)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
                Divider().background(Color.bkBorder)
            }

            if filtered.isEmpty {
                Spacer()
                Text(emptyText)
                    .font(.caption)
                    .foregroundColor(.bkSecondary)
                    .multilineTextAlignment(.center)
                    .padding(16)
                Spacer()
            } else {
                List(filtered, selection: $selectedID) { rel in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text(rel.tagName)
                                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                .foregroundColor(.bkPrimary)
                                .lineLimit(1)
                            if rel.isPrerelease { TagBadge("pre") }
                            Spacer()
                            Text(rel.age).font(.caption2).foregroundColor(.bkSecondary)
                        }
                        Text(rel.repoFullName).font(.caption).foregroundColor(.bkSecondary).lineLimit(1)
                    }
                    .padding(.vertical, 4)
                }
                .listStyle(.plain)
                .background(Color.bkBackground)
            }

            Divider().background(Color.bkBorder)
            HStack {
                SyncStatusView()
                Spacer()
                Text("\(filtered.count)").font(.caption).foregroundColor(.bkSecondary)
            }
            .padding(.horizontal, 8).padding(.vertical, 4)
        }
    }

    private var emptyText: String {
        if appState.repositories.isEmpty {
            return "Add repositories in Repository Registry to track their releases."
        }
        if appState.releases.isEmpty {
            return appState.isFetchingReleases ? "Checking for releases…" : "No releases found yet. Press ⌘R to check."
        }
        return "No releases match."
    }

    @ViewBuilder
    private var detailPanel: some View {
        if let rel = selectedRelease {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(rel.tagName)
                                .font(.title2.bold())
                                .foregroundColor(.bkPrimary)
                                .textSelection(.enabled)
                            if !rel.name.isEmpty && rel.name != rel.tagName {
                                Text(rel.name)
                                    .font(.subheadline)
                                    .foregroundColor(.bkSecondary)
                            }
                            Text(rel.repoFullName)
                                .font(.caption)
                                .foregroundColor(.bkSecondary)
                        }
                        Spacer()
                        if let url = URL(string: rel.htmlURL), !rel.htmlURL.isEmpty {
                            Link(destination: url) {
                                Label("Open on \(hostName(forLink: rel.htmlURL))", systemImage: "arrow.up.right.square")
                                    .font(.caption)
                            }
                            .foregroundColor(.bkSecondary)
                        }
                    }

                    HStack(spacing: 20) {
                        infoChip("Published", rel.publishedDate.map { $0.formatted(date: .abbreviated, time: .shortened) } ?? "unknown")
                        infoChip("Age", rel.age)
                        infoChip("Prerelease", rel.isPrerelease ? "Yes" : "No")
                    }

                    if !rel.body.isEmpty {
                        Divider().background(Color.bkBorder)
                        SectionLabel("Release notes")
                        Text(rel.body)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundColor(.bkPrimary)
                            .textSelection(.enabled)
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Color.bkBackground)
        } else {
            VStack {
                Image(systemName: "antenna.radiowaves.left.and.right")
                    .font(.system(size: 48))
                    .foregroundColor(.bkBorder)
                Text("Select a release")
                    .foregroundColor(.bkSecondary)
                    .padding(.top, 8)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.bkBackground)
        }
    }

    private func infoChip(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption2).foregroundColor(.bkSecondary)
            Text(value).font(.caption.weight(.semibold)).foregroundColor(.bkPrimary)
        }
    }
}
