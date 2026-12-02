import SwiftUI

@main
struct WatchTowerApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appState)
                .frame(minWidth: 920, minHeight: 620)
                .preferredColorScheme(.dark)
        }
        .windowStyle(.titleBar)
        .commands {
            CommandGroup(after: .newItem) {
                Divider()
                Button("New Record") {}
                    .keyboardShortcut("n", modifiers: .command)
                Divider()
                Button("Export Records (JSON)…") {
                    appState.exportRecordsToFile()
                }
                .keyboardShortcut("e", modifiers: .command)
                Button("Create Backup…") {
                    appState.createBackupAction()
                }
                .keyboardShortcut("b", modifiers: [.command, .shift])
            }
        }
    }
}

extension AppState {
    func exportRecordsToFile() {
        guard let data = try? ExportService.exportRecordsJSON(records: records, gates: gates) else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "watchtower-export.json"
        panel.allowedContentTypes = [.json]
        if panel.runModal() == .OK, let url = panel.url {
            try? data.write(to: url)
            Task { @MainActor in
                self.objectWillChange.send()
            }
        }
    }

    func createBackupAction() {
        do {
            _ = try BackupManager.shared.createBackup()
            loadAll()
        } catch {
            print("[Backup] \(error.localizedDescription)")
        }
    }
}
