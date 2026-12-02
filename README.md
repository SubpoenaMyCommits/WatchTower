# NOTORYX WATCHTOWER

Native macOS release-operations dashboard for NOTORYX and GhostWave.

Tracks builds, protocol gates, repositories, evidence, and release readiness across MeshCore and Meshtastic workspaces — all stored locally in SQLite.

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

Releases published to [SubpoenaMyCommits/WatchTower-releases](https://github.com/SubpoenaMyCommits/WatchTower-releases).
