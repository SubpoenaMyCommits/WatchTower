import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var appState: AppState

    @State private var tokenDraft = ""
    @State private var tokenMessage: String?

    var body: some View {
        Form {
            Section {
                Toggle("Check for new releases automatically", isOn: $appState.autoRefreshEnabled)
                Picker("Check every", selection: $appState.autoRefreshMinutes) {
                    Text("15 minutes").tag(15)
                    Text("30 minutes").tag(30)
                    Text("1 hour").tag(60)
                    Text("3 hours").tag(180)
                }
                .disabled(!appState.autoRefreshEnabled)
                Toggle("Notify me when a new release appears", isOn: $appState.notificationsEnabled)
                LabeledContent("Last checked", value: lastCheckedText)
            } header: {
                Text("Refresh")
            }

            Section {
                LabeledContent("Status", value: appState.hasGitLabToken ? "Token saved" : "No token")
                SecureField("Access token", text: $tokenDraft)
                HStack {
                    Button("Save Token") { saveToken() }
                        .disabled(tokenDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    Button("Remove Token", role: .destructive) {
                        appState.clearGitLabToken()
                        tokenMessage = "Token removed."
                    }
                    .disabled(!appState.hasGitLabToken)
                    if let tokenMessage {
                        Text(tokenMessage).font(.caption).foregroundColor(.secondary)
                    }
                }
            } header: {
                Text("GitLab")
            } footer: {
                Text("Public GitLab projects need no token. For private projects, create a token with only the read_api scope. It is kept in your macOS Keychain and sent only to gitlab.com.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var lastCheckedText: String {
        guard let date = appState.lastSyncDate else { return "Never" }
        return date.formatted(date: .abbreviated, time: .shortened)
    }

    private func saveToken() {
        if appState.setGitLabToken(tokenDraft) {
            tokenDraft = ""
            tokenMessage = "Token saved."
            appState.refreshAll()
        } else {
            tokenMessage = "Could not save to the Keychain."
        }
    }
}
