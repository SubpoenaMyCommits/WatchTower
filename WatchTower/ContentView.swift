import SwiftUI

struct ContentView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedModule: Module = .commandCenter

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 200, ideal: 220)
        } detail: {
            detail(for: selectedModule)
                .id(selectedModule)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.bkBackground)
        }
        .background(Color.bkBackground)
        .onAppear { appState.loadAll() }
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        List(selection: $selectedModule) {
            ForEach(ModuleSection.allCases, id: \.self) { section in
                Section(section.rawValue) {
                    ForEach(section.modules) { module in
                        Label(module.displayName, systemImage: module.systemImage)
                            .tag(module)
                            .foregroundColor(.bkPrimary)
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .background(Color.bkSurface)
        .safeAreaInset(edge: .bottom) {
            workspacePicker
        }
    }

    private var workspacePicker: some View {
        HStack {
            Text("Workspace")
                .font(.caption)
                .foregroundColor(.bkSecondary)
            Spacer()
            Picker("", selection: $appState.workspace) {
                ForEach(Workspace.allCases) { ws in
                    Text(ws.displayName).tag(ws)
                }
            }
            .labelsHidden()
            .frame(width: 120)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.bkSurface)
        .overlay(Rectangle().frame(height: 1).foregroundColor(.bkBorder), alignment: .top)
    }

    // MARK: - Detail routing

    @ViewBuilder
    private func detail(for module: Module) -> some View {
        switch module {
        case .commandCenter:        CommandCenterView()
        case .releaseRadar:         ReleaseRadarView()
        case .releaseGate:          ReleaseGateView()
        case .repositoryRegistry:   RepositoryRegistryView()
        case .commitIntelligence:   CommitIntelligenceView()
        case .bugIntelligence:      BugIntelligenceView()
        case .featureRadar:         FeatureRadarView()
        case .regressionLab:        RegressionLabView()
        case .hardwareMatrix:       HardwareMatrixView()
        case .protocolIntelligence: ProtocolIntelligenceView()
        case .engineeringBacklog:   EngineeringBacklogView()
        case .testLibrary:          TestLibraryView()
        case .securityCenter:       SecurityCenterView()
        case .evidenceVault:        EvidenceVaultView()
        case .auditHistory:         AuditHistoryView()
        }
    }
}
