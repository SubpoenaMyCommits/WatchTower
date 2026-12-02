import SwiftUI

struct ReleaseRadarView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedRelease: AppRelease?
    @State private var searchText = ""

    private var filtered: [AppRelease] {
        guard !searchText.isEmpty else { return appState.releases }
        return appState.releases.filter {
            $0.repoFullName.localizedCaseInsensitiveContains(searchText) ||
            $0.tagName.localizedCaseInsensitiveContains(searchText) ||
            $0.name.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        HSplitView {
            listPanel
                .frame(minWidth: 260, maxWidth: 340)
            detailPanel
        }
        .background(Color.bkBackground)
        .navigationTitle("Release Radar")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    for repo in appState.repositories {
                        appState.fetchReleasesForRepository(repo)
                    }
                } label: {
                    if appState.isFetchingReleases {
                        ProgressView().scaleEffect(0.7)
                    } else {
                        Label("Refresh All", systemImage: "arrow.clockwise")
                    }
                }
                .disabled(appState.isFetchingReleases || appState.repositories.isEmpty)
            }
        }
    }

    private var listPanel: some View {
        VStack(spacing: 0) {
            SearchBar(text: $searchText)
                .padding(.horizontal, 8).padding(.vertical, 6)
            Divider().background(Color.bkBorder)
            if filtered.isEmpty {
                Spacer()
                Text(appState.repositories.isEmpty ? "Add repositories to track releases." : "No releases found.")
                    .font(.caption)
                    .foregroundColor(.bkSecondary)
                    .multilineTextAlignment(.center)
                    .padding(16)
                Spacer()
            } else {
                List(filtered, id: \.id, selection: $selectedRelease) { rel in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text(rel.tagName)
                                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                .foregroundColor(.bkPrimary)
                            if rel.isPrerelease {
                                Text("pre").font(.system(size: 9, weight: .bold)).foregroundColor(.bkBorder)
                                    .padding(.horizontal, 4).padding(.vertical, 1)
                                    .overlay(RoundedRectangle(cornerRadius: 3).stroke(Color.bkBorder))
                            }
                        }
                        Text(rel.repoFullName).font(.caption).foregroundColor(.bkSecondary)
                        Text(rel.age).font(.caption2).foregroundColor(.bkBorder)
                    }
                    .padding(.vertical, 4)
                    .tag(rel)
                }
                .listStyle(.plain)
                .background(Color.bkBackground)
            }
        }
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
                            if !rel.name.isEmpty && rel.name != rel.tagName {
                                Text(rel.name)
                                    .font(.subheadline)
                                    .foregroundColor(.bkSecondary)
                            }
                            Text(rel.repoFullName)
                                .font(.caption)
                                .foregroundColor(.bkBorder)
                        }
                        Spacer()
                        Link(destination: URL(string: rel.htmlURL)!) {
                            Label("GitHub", systemImage: "arrow.up.right.square")
                                .font(.caption)
                        }
                        .foregroundColor(.bkSecondary)
                    }

                    HStack(spacing: 20) {
                        infoChip("Published", rel.publishedDate.map { $0.formatted(date: .abbreviated, time: .omitted) } ?? "unknown")
                        infoChip("Age", rel.age)
                        infoChip("Prerelease", rel.isPrerelease ? "Yes" : "No")
                    }

                    if !rel.body.isEmpty {
                        Divider().background(Color.bkBorder)
                        Text("Release Notes")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.bkBorder)
                        Text(rel.body)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundColor(.bkSecondary)
                            .textSelection(.enabled)
                    }
                }
                .padding(20)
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
            Text(label).font(.caption2).foregroundColor(.bkBorder)
            Text(value).font(.caption.weight(.semibold)).foregroundColor(.bkSecondary)
        }
    }
}
