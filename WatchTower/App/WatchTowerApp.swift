import SwiftUI

extension Notification.Name {
    static let wtNewItem      = Notification.Name("watchtower.newItem")
    static let wtSaveRecord   = Notification.Name("watchtower.saveRecord")
    static let wtDeleteRecord = Notification.Name("watchtower.deleteRecord")
    static let wtFocusSearch  = Notification.Name("watchtower.focusSearch")
}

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
            CommandGroup(replacing: .newItem) {
                Button("New Item") { post(.wtNewItem) }
                    .keyboardShortcut("n", modifiers: .command)
            }
            // After, not replacing: the standard group holds Close (⌘W).
            CommandGroup(after: .saveItem) {
                Divider()
                Button("Save Record") { post(.wtSaveRecord) }
                    .keyboardShortcut("s", modifiers: .command)
                Button("Delete Record…") { deleteCommand() }
                    .keyboardShortcut(.delete, modifiers: .command)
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
            CommandGroup(after: .pasteboard) {
                Divider()
                Button("Find") { post(.wtFocusSearch) }
                    .keyboardShortcut("f", modifiers: .command)
            }
            CommandMenu("Repositories") {
                Button("Refresh All") { appState.refreshAll() }
                    .keyboardShortcut("r", modifiers: .command)
                    .disabled(appState.isFetchingReleases)
            }
        }

        Settings {
            SettingsView()
                .environmentObject(appState)
                .preferredColorScheme(.dark)
        }
    }

    private func post(_ name: Notification.Name) {
        NotificationCenter.default.post(name: name, object: nil)
    }

    // ⌘⌫ keeps its usual meaning while typing: delete to the start of the line.
    private func deleteCommand() {
        if let textView = NSApp.keyWindow?.firstResponder as? NSTextView {
            textView.deleteToBeginningOfLine(nil)
        } else {
            post(.wtDeleteRecord)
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
