import SwiftUI

struct SecurityCenterView: View {
    @EnvironmentObject var appState: AppState
    @State private var showingBackupSheet = false

    private var backups: [Backup] { appState.backups }

    var body: some View {
        HSplitView {
            VStack(alignment: .leading, spacing: 0) {
                backupPanel
                Divider().background(Color.bkBorder)
                RecordListView(module: .securityCenter)
            }
            .frame(minWidth: 300, maxWidth: 400)
            backupDetailPanel
        }
        .background(Color.bkBackground)
        .navigationTitle("Security Center")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    do {
                        _ = try BackupManager.shared.createBackup()
                        appState.loadAll()
                    } catch {
                        print("[Backup] \(error.localizedDescription)")
                    }
                } label: {
                    Label("Create Backup", systemImage: "externaldrive.badge.plus")
                }
            }
        }
    }

    private var backupPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("BACKUPS").font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundColor(.bkBorder).tracking(2)
                .padding(.horizontal, 12).padding(.top, 12).padding(.bottom, 6)
            if backups.isEmpty {
                Text("No backups yet.").font(.caption).foregroundColor(.bkSecondary)
                    .padding(.horizontal, 12).padding(.bottom, 8)
            } else {
                ForEach(backups.prefix(5), id: \.id) { backup in
                    HStack(spacing: 8) {
                        Image(systemName: backup.isVerified ? "checkmark.circle.fill" : "circle")
                            .font(.caption).foregroundColor(.bkBorder)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(backup.filename).font(.system(size: 11, design: .monospaced))
                                .foregroundColor(.bkPrimary).lineLimit(1)
                            Text("\(backup.sizeFormatted) · v\(backup.schemaVersion)")
                                .font(.caption2).foregroundColor(.bkSecondary)
                        }
                        Spacer()
                        Text(backup.createdAt, style: .date).font(.caption2).foregroundColor(.bkBorder)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 4)
                }
            }
        }
    }

    private var backupDetailPanel: some View {
        BackupManagerView()
    }
}

struct BackupManagerView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedBackup: Backup?
    @State private var verifyResult: String?
    @State private var recoverySavePanel = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("BACKUP MANAGER").font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundColor(.bkBorder).tracking(2)

            List(appState.backups, id: \.id, selection: $selectedBackup) { backup in
                VStack(alignment: .leading, spacing: 2) {
                    Text(backup.filename).font(.system(size: 12, design: .monospaced)).foregroundColor(.bkPrimary)
                    HStack(spacing: 8) {
                        Text(backup.sizeFormatted).font(.caption2).foregroundColor(.bkSecondary)
                        Text("Schema v\(backup.schemaVersion)").font(.caption2).foregroundColor(.bkBorder)
                        if backup.isVerified {
                            Text("Verified").font(.caption2).foregroundColor(.bkSecondary)
                        }
                    }
                    Text(backup.createdAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption2).foregroundColor(.bkBorder)
                }
                .padding(.vertical, 4)
                .tag(backup)
            }
            .listStyle(.plain)
            .background(Color.bkBackground)
            .frame(minHeight: 100)

            if let backup = selectedBackup {
                Divider().background(Color.bkBorder)

                HStack(spacing: 12) {
                    Button("Verify Integrity") {
                        do {
                            let ok = try BackupManager.shared.verifyBackup(backup)
                            verifyResult = ok ? "✓ Integrity verified" : "✗ Checksum mismatch"
                            appState.loadAll()
                        } catch {
                            verifyResult = "Error: \(error.localizedDescription)"
                        }
                    }
                    Button("Create Recovery Copy…") {
                        let panel = NSSavePanel()
                        panel.nameFieldStringValue = "recovery_\(backup.filename)"
                        if panel.runModal() == .OK, let dest = panel.url {
                            do {
                                try BackupManager.shared.createRecoveryCopy(from: backup, to: dest)
                                verifyResult = "✓ Recovery copy saved to \(dest.lastPathComponent)"
                                appState.loadAll()
                            } catch {
                                verifyResult = "Error: \(error.localizedDescription)"
                            }
                        }
                    }
                }

                if let result = verifyResult {
                    Text(result).font(.caption).foregroundColor(.bkSecondary)
                }
            }
            Spacer()
        }
        .padding(16)
        .background(Color.bkBackground)
    }
}
