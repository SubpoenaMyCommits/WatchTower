# NOTORYX WATCHTOWER

Native macOS release operations dashboard for NOTORYX.

Tracks releases, commits, protocol gates, repositories, evidence, and release readiness across MeshCore and Meshtastic workspaces. Everything is stored locally in SQLite.

## Live data

- Add GitHub or GitLab repositories in Repository Registry (paste a link or type the names).
- Releases and recent commits are fetched on launch, then on a timer (30 minutes by default).
- A macOS notification appears when a repository publishes a new release.
- Public projects need no sign in. For private GitLab projects, add a read_api token in Settings. It is kept in the macOS Keychain and sent only to gitlab.com.

## Keyboard shortcuts

| Keys | Action |
|---|---|
| ⌘N | New record (new repository in Repository Registry) |
| ⌘S | Save the open record |
| ⌘⌫ | Delete the selected record |
| ⌘F | Jump to the search box |
| ⌘R | Refresh all repositories |
| ⌘, | Settings |

## Requirements

- macOS 13.0+ (Intel x86_64)
- Xcode 15+

## Build

```bash
bash scripts/build.sh
bash scripts/package-dmg.sh
```

Or open `WatchTower.xcodeproj` in Xcode and build the **WatchTower** scheme.

## Database

App data lives at:

```
~/Library/Application Support/NOTORYX WATCHTOWER/watchtower.sqlite
```

Backups are stored alongside in `backups/` and verified with SHA-256.

## Modules

| Section | Module |
|---|---|
| Overview & Release | Command Center, Release Radar, Release Gate |
| Repositories & Changes | Repository Registry, Commit Intelligence, Bug Intelligence, Feature Radar |
| Engineering & Verification | Regression Lab, Hardware Matrix, Protocol Intelligence, Engineering Backlog, Test Library |
| Security/Evidence/History | Security Center, Evidence Vault, Audit History |

## Workspaces

Switch between **MeshCore** and **Meshtastic** using the picker at the bottom of the sidebar. Each workspace has its own records, gates, and repositories.

---

Releases published to [Notoryx/WatchTower-releases](https://gitlab.com/Notoryx/WatchTower-releases).
