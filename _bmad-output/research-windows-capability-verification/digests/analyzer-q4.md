# Analyzer Q4 — Windows storage, credentials, Jev and recovery

Commit: `3643a0e5f77c584c81eb4849aaf622b7fdd94cce`; 13 files.

- **Load-bearing:** SQLite/Outbox/recovery has Windows CI coverage through platform-neutral Rust workspace and host tests, not a packaged Windows restart E2E. `.github/workflows/architecture.yml:13-19,44-47 (workspace job) @ 3643a0e`.
- `SqliteTaskStore::commit` updates current state, appends event and Outbox in one immediate transaction. `crates/adapters/src/task_store.rs:2349-2402 (TaskStore::commit) @ 3643a0e`.
- Unencrypted storage tests prove persistence, conflict rollback and running→interrupted recovery; restart recovery tests prove bounded pagination, partial progress on later failure, repeatability and one event/Outbox per recovered task. `crates/adapters/src/task_store.rs:3231-3315 (unencrypted_storage...) @ 3643a0e`; `:4148-4236 (restart_recovery...)`.
- `TaskHost::open` opens unencrypted SQLite and loops `recover_running(...,100)` before opening runtime access; failures block host availability. `apps/desktop/src/lib.rs:177-208 (TaskHost::open) @ 3643a0e`; `crates/application/src/lib.rs:827-837 (recover_running) @ 3643a0e`.
- A Windows-CI host integration test opens a real `TaskHost` over two running tasks and sees both interrupted, but it runs inside Rust tests, not the packaged desktop. `apps/desktop/src/lib.rs:764-810 (host_locks_recovers...) @ 3643a0e`.
- **Load-bearing:** Windows BU-S2 product evidence restarts after Browser finish and proves completed-reference persistence, not running→interrupted recovery. `apps/desktop/evidence/bu-s2-windows-20261025/verify-windows.ps1:169-183 @ 3643a0e`.
- **Load-bearing:** Credential Manager evidence is an isolated encrypted-storage Spike. Product `TaskHost` uses `open_unencrypted`, and no product Credential Manager wiring was found. `spikes/encrypted-context-storage/credential-manager.ps1:7-62 (CredentialProbe::Run) @ 3643a0e`; `apps/desktop/src/lib.rs:193-206 (TaskHost::open) @ 3643a0e`.
- Jev configuration validation and SQLite one-row roundtrip run in Windows CI. `crates/application/src/jev_config.rs:58-115 (validate/tests) @ 3643a0e`; `crates/adapters/src/task_store.rs:2705-2727 (jev_config_roundtrips...) @ 3643a0e`.
- **Load-bearing:** native Jev settings evidence is macOS-only; `spikes/jev-ultrafast` explicitly does not integrate Gateway/SQLite/tasks and has no committed Windows result. `apps/desktop/evidence/ex-s2-jev-config-macos-20260922/independent-221211/result.json:1-11 @ 3643a0e`; `spikes/jev-ultrafast/README.md:1-34 @ 3643a0e`.
