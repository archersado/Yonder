# Locator digest: support and spikes

Commit: `3643a0e5f77c584c81eb4849aaf622b7fdd94cce`

## Foundation and transports

- `Cargo.toml:3-4 (workspace.members/workspace.exclude) @ 3643a0e` separates product workspace members from Spike crates.
- `spikes/desktop-foundation/EVIDENCE.md:35-50 @ 3643a0e` proves Windows build, Named Pipe roundtrip, startup and resource budget, while leaving tray and transparency/topmost manual evidence open.
- `spikes/agent-input/windows_named_pipe_probe.ps1:12-57 @ 3643a0e` proves a bidirectional input fixture; `spikes/agent-input/EVIDENCE.md:26` says product wiring remained deferred.
- `spikes/cloud-connector/src/main.rs:19 @ 3643a0e` and `evidence/windows-20261024/result.json` prove trusted WSS/reconnect in isolation; `EVIDENCE.md:15` says it does not authorize product connection.

## Execution Spikes

- `spikes/cua-driver-comparison/RESULTS.md:31-74 @ 3643a0e` records Windows trycua/Qwen observations: trycua Notepad/Explorer successes, modern XAML shortcut failure, high-integrity WPS UIPI rejection and crash recovery.
- `spikes/command-executor/windows-probe.rs:69-157 @ 3643a0e` and its Windows result prove structured args, Job Object process-tree stop and bounded output in isolation.
- `spikes/file-identity/windows-probe.ps1:16-139 @ 3643a0e` and its result prove Windows file identity, alias locks, traversal rejection, atomic commit and Word lock rejection in isolation.
- `spikes/ooxml-adapter-comparison/src/main.rs:37 @ 3643a0e`, `RESULTS.md:12`, and `verify-office-windows.ps1:12` prove OOXML transforms and Office reopen checks, not a Gateway product chain.
- `spikes/jev-ultrafast/README.md:3-32 @ 3643a0e` identifies a fixed-candidate isolated probe with no product Gateway/SQLite/real task integration and no Windows run artifact.

## Capture, context, voice and attachments

- `spikes/region-capture/windows-probe.cpp:88-253 @ 3643a0e`, `run-windows.ps1:47-162`, and `README.md:13-33` prove bounded 96/192 DPI WGC capture but distinguish technology evidence from full product interaction.
- `spikes/windows-context-native-messaging/foreground-window.ps1:1 @ 3643a0e`, `native-host.cs:6`, `operation-hook.cs:6-37`, and `RESULTS.md:9-22` prove isolated foreground/context, browser Native Messaging and explicit Recording hook lifecycle.
- `spikes/recording-capture/README.md:1-18 @ 3643a0e` contains macOS recording only.
- `spikes/voice-input/windows-capability-probe.ps1:3-13 @ 3643a0e` is capability-only; `windows-explicit-probe.cpp:41-206` opened the microphone after explicit START, but `evidence/windows-20261102/explicit-capture-retest-result.json:28` still records overall failure; sparse identity registration also failed.
- `spikes/agent-input-attachment/probe.py:19-118 @ 3643a0e` and its result prove framing/hash/session boundaries without attachment content.

## Storage and CI

- `spikes/encrypted-context-storage/src/main.rs:5-80 @ 3643a0e`, `RESULTS.md:7-11`, and `credential-manager.ps1:7` prove SQLCipher/FTS/Outbox/AES-GCM/Credential Manager technical behavior; `RESULTS.md:32` says this does not change the MVP product scope.
- `.github/workflows/architecture.yml:18-45 @ 3643a0e` runs a Windows/macOS matrix for scripts and Workspace tests.

## History anchors

- `Cargo.toml:3-4` is the top-level product/Spike split.
- Product-wiring deferral anchors occur in Agent input, cloud connector, Command, Jev, encryption and region-capture evidence documents.
- Relevant commits located by paths include `7b73851`, `fa976ed`, `4bf81af`, and `a981dfb`.
