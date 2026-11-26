# Locator digest: apps

Commit: `3643a0e5f77c584c81eb4849aaf622b7fdd94cce`

## Product composition

- `apps/desktop/src/main.rs:1230 (main) @ 3643a0e` is the Tauri composition root; it opens `TaskHost` and `AgentInputHub`.
- `apps/desktop/src/main.rs:1269 (main) @ 3643a0e` starts `local_agent_socket::Server` on macOS and Windows; `:1275` provides the environment-gated stdio ingress.
- `apps/desktop/src/local_agent_socket.rs:39 (LOCAL_PIPE_NAME) @ 3643a0e` defines the Windows pipe; `:97 (Server)` owns its lifecycle; `:216 (exchange)` binds identity and forwards requests to one `GatewaySession`.
- `apps/yonder-cli/src/main.rs:82 (gateway) @ 3643a0e` connects to the local transport and performs `gateway.hello`; `:123 (request)` maps MCP calls; `:402 (tools)` exposes task, BUA and CUA tools.
- `apps/desktop/src/lib.rs:157 (TaskHost) @ 3643a0e`, `:179 (TaskHost::open)` and `:428 (TaskHost::query_session)` are the desktop host and runtime injection points.

## Execution chains

- `apps/desktop/src/lib.rs:107 (ego_browser_path) @ 3643a0e` and `:137 (trusted_ego_runtime)` discover and constrain the Windows ego-lite runtime; `:210 (TaskHost::open)` builds the bridge.
- `apps/desktop/src/lib.rs:213-229 (TaskHost::open) @ 3643a0e` builds CUA only under the source's platform guards; `:435-466 (TaskHost::query_session)` decides whether Browser/CUA ports reach the Gateway.
- `apps/desktop/evidence/bu-s2-windows-20261025/result.json:6 @ 3643a0e` records a real current-user pipe and Browser capability; `:32` records that CUA was not executed.
- `apps/desktop/evidence/tm-s6-running-dock-windows-20261101/verify-running-dock.ps1:38 @ 3643a0e` calls real `browser.execute`; its result records `ego_lite_executed=true` and `cua_executed=false`.
- No Command/File/Document execution Port or MCP tool was located under `apps/`; Jev exposes configuration selection only.

## Capture and input

- `apps/desktop/src/main.rs:389 (region_preview_open) @ 3643a0e`, `:505 (region_preview_capture)`, `:531`, and `:550 (region_preview_submit)` form the Windows product region-capture and Agent-input chain.
- `apps/desktop/src/region_capture_windows.rs:77 (capture_region) @ 3643a0e`, `:106 (monitor_selection)`, and `:141 (capture_monitor_region)` implement WGC/D3D11 capture.
- `apps/desktop/src/windows_display_watch.rs:30 (window_proc) @ 3643a0e` and `:110 (start)` implement display-change handling.
- `apps/desktop/src/main.rs:325 (current_source_application) @ 3643a0e` returns no source application on non-macOS platforms.
- `apps/desktop/src/agent_input.rs:65 (AgentInputHub) @ 3643a0e`, `:171 (deliver_voice)`, and `:240` route voice/selection input; `local_agent_socket.rs:349-362 (exchange)` sends attachment frames.
- `apps/desktop/src/voice_input.rs:248 (start_native) @ 3643a0e` dispatches by platform; `:254` explicitly returns that the Windows native Adapter remains in Spike validation.
- No product Recording runtime was located; `recording` occurs as presentation state only.

## Storage, recovery, Jev

- `apps/desktop/src/lib.rs:203 (TaskHost::open) @ 3643a0e` invokes recovery before serving; `:765` tests host locking, recovery and identity isolation using real SQLite.
- `apps/desktop/src/lib.rs:547 (TaskHost::jev_config) @ 3643a0e` and `:554 (save_jev_config)` expose Jev configuration, while located evidence is macOS-only.
- Credential Store, keyring and SQLCipher product integration were not located under `apps/`.

## Native evidence

- `apps/desktop/evidence/ag-s6-agent-registration-windows-20261101/verify-native-registration.ps1:58-83 @ 3643a0e` starts real desktop, exercises current-user pipe registration/revocation, UI and restart persistence; result says CUA was not executed.
- `apps/desktop/evidence/tm-s6-running-dock-windows-20261101/verify-running-dock.ps1:34-43 @ 3643a0e` proves real desktop + Named Pipe + ego-lite lifecycle.
- `apps/desktop/evidence/cx-s2-display-change-windows-20261101/verify-synthetic-display-notification.ps1:51 @ 3643a0e` explicitly uses synthetic `WM_DISPLAYCHANGE`; `:137` verifies cleanup.
- `apps/desktop/evidence/vi-s1-windows-20261024/fallback-result.json:1 @ 3643a0e` proves a visible Windows voice entry and explicit fallback, not speech execution.
- `apps/desktop/evidence/ds-s2-windows-20261101/native-task-space-result.json:1322 @ 3643a0e` records a passed native task-space flow and `cua_executed=false`.

## History anchors

- Voice fallback: `7048c2a`, `fa976ed` via `apps/desktop/src/voice_input.rs:254`.
- Region capture product wiring: `4bf81af`, `a981dfb` via `region_capture_windows.rs:77`.
- Windows ego-lite and display watcher: `fa976ed`.
- Product Named Pipe/registration: `fa16f60`, `450554d`, `fa976ed`.
- Jev configuration only: `08f5d7a`, `2032519`.
