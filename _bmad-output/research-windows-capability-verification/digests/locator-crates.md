# Locator digest: crates

Commit: `3643a0e5f77c584c81eb4849aaf622b7fdd94cce`

## Gateway and capabilities

- `crates/application/src/gateway.rs:142 (GatewaySession) @ 3643a0e`, `:371 (handle_encoded_with_runtimes)`, `:942`, and `:991` hold negotiation and derive capability availability from injected runtime Ports.
- `crates/application/src/lib.rs:198 (TaskStore) @ 3643a0e`, `:638 (events)`, and `:653 (cancel_pending)` are task-control use cases.
- `crates/protocol/src/lib.rs:17 (Capability) @ 3643a0e`, `:466 (Request)`, and `:797 (QueryResult)` define the common protocol.
- Desktop startup, Named Pipe listener and CLI ingress are not in `crates/`.

## Execution

- `crates/application/src/gateway.rs:498`, `:532`, and `:562 @ 3643a0e` dispatch BUA, CUA and CUA step or return unavailable when Ports are absent.
- `crates/adapters/src/ego_lite.rs:18 (EgoLiteBridge) @ 3643a0e`, `:98 (run)`, and `:203 (impl BrowserUsePort)` implement ego-lite, including a Windows PowerShell path.
- `crates/adapters/src/cua.rs:54 (CuaWorker) @ 3643a0e` and `:326 (impl ComputerUsePort)` are cross-platform worker mechanics; `:30 (MacosFrontmostTarget)` is the only concrete WorkTarget in this file.
- `crates/adapters/src/cua_worker.mjs:8 (driver) @ 3643a0e` invokes SDK tools and pre/post Observe.
- `crates/adapters/src/document.rs:24 (OoxmlDocumentAdapter) @ 3643a0e` and `:201 (impl DocumentPort)` implement pure Rust OOXML, but no Gateway request exposes it.
- No Command/File Port or protocol execution request was located under `crates/`.

## Input and capture

- `crates/application/src/region_preview.rs:19 (Session) @ 3643a0e` and `:63 (capture)` are platform-neutral preview state only.
- `crates/application/src/agent_input.rs:36 (AgentInputSink) @ 3643a0e`, `:44 (submit)`, and `:67 (submit_selection)` route voice and selection attachment input.
- No Windows native capture, native context, Recording or speech implementation was located under `crates/`.

## Storage and Jev

- `crates/adapters/src/task_store.rs:15 (SqliteTaskStore) @ 3643a0e` contains task/event/Outbox/attempt/Jev persistence.
- Tests at `:2706`, `:2918`, `:3032`, `:3232`, `:4149`, and `:5792 @ 3643a0e` cover Jev config, cancellation, registration, unencrypted persistence, restart recovery and encrypted transaction rollback.
- `crates/application/src/lib.rs:829 (recover_running) @ 3643a0e` performs recovery without replay.
- `crates/application/src/jev_config.rs:20 (JevConfig) @ 3643a0e` has validation tests; no Jev decision loop/runtime was located.
- No Windows Credential Store implementation/test was located under `crates/`.

## Evidence

- `crates/adapters/evidence/bu-s1-windows-20261025/result.json:8-30 @ 3643a0e` records real ego-lite lifecycle and persistence and explicitly `cua_executed=false`.
- `crates/adapters/examples/ego_lite_bridge_check.rs:2 @ 3643a0e` and `ego_lite_persistence_check.rs:2` are Windows-capable probes.
- `crates/adapters/examples/cua_dispatch_check.rs:12 @ 3643a0e` is not platform-guarded, but the located Windows evidence did not execute it.
- `crates/adapters/examples/work_focus_check.rs:1 @ 3643a0e` only runs on macOS.
- Document tests are pure component tests and not Windows Office/WPS product E2E.

## History anchors

- CUA worker/protocol: `7b73851`, `fa976ed`.
- BUA bridge/evidence: `7b73851`, `fa976ed`.
- Region preview: `886554d`, `4a911ec`, `3cb1ebf`, `a8d52a8`, `4bf81af`, `fa976ed`, `a981dfb`.
- Agent input: `7b73851`, `4a911ec`, `fa976ed`.
- Jev config/store: `08f5d7a`, `1b833f4`, `fa976ed`.
