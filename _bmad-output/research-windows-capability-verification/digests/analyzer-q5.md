# Analyzer Q5 — Windows native and E2E evidence boundary

Commit: `3643a0e5f77c584c81eb4849aaf622b7fdd94cce`; 15-file budget exhausted.

## Product-level evidence

- **Load-bearing:** Agent registration crosses native UI, authorization, session/task control, persistence and restart; it explicitly does not execute CUA. `apps/desktop/evidence/ag-s6-agent-registration-windows-20261101/native-agent-registration-result.json:2-9,56-74 @ 3643a0e`.
- **Load-bearing:** BU-S2 crosses current-user Named Pipe, Gateway capability, ego-lite task lifecycle, observed attempts, events, task completion, restart persistence and Task Space UI; it explicitly does not execute CUA. `apps/desktop/evidence/bu-s2-windows-20261025/result.json:2-34 @ 3643a0e`.
- Product BUA presentation evidence proves formal desktop status application, with a 14.225 ms executing-state bound; other timings include external completion/terminal pulse. `apps/desktop/evidence/ds-s1-windows-20261101/native-bua-presentation-latency-result.json:2-72 @ 3643a0e`.

## Adapter-only evidence

- Windows ego-lite Adapter evidence proves create/observe/handoff/takeover/finish and persistence, but not Gateway/UI; BU-S2 supplies the product closure. `crates/adapters/evidence/bu-s1-windows-20261025/result.json:2-31 @ 3643a0e`.

## Spike-only or incomplete evidence

- Desktop foundation proves minimal Tauri build, pipe roundtrip, startup and resource budget, leaving some visual checks manual. `spikes/desktop-foundation/EVIDENCE.md:23-50 @ 3643a0e`.
- Agent-input pipe and WSS evidence is an isolated fixture and records product wiring as deferred. `spikes/agent-input/EVIDENCE.md:6-26 @ 3643a0e`.
- Cloud Connector evidence does not authorize product wiring and does not provide Windows product evidence. `spikes/cloud-connector/EVIDENCE.md:3-15 @ 3643a0e`.
- **Load-bearing:** CUA evidence directly calls Qwen/trycua SDKs, proving selected native actions/fail-closed behavior and recovery, not Gateway→Application→Driver→Observe→events/UI. `spikes/cua-driver-comparison/RESULTS.md:12-15,31-74 @ 3643a0e`.
- Command Job Object, File identity/atomic write, OOXML Office reopen, context/Recording and encrypted storage each have independent Windows probes only. `spikes/command-executor/evidence/windows-20261023/result.json:1 @ 3643a0e`; `spikes/file-identity/evidence/windows-20261024/result.json:1 @ 3643a0e`; `spikes/ooxml-adapter-comparison/evidence/windows-20261023/office-result-retry.json:1 @ 3643a0e`; `spikes/windows-context-native-messaging/RESULTS.md:5-22 @ 3643a0e`; `spikes/encrypted-context-storage/RESULTS.md:5-32 @ 3643a0e`.
- Region-capture probe proves 200%/negative-coordinate WGC behavior and cleanup, but its evidence provenance is `working-tree`; it does not itself prove product selection→attachment→Agent delivery. `spikes/region-capture/evidence/windows-20261104/result.json:2-98 @ 3643a0e`.
- **Load-bearing:** Windows voice native probe opens the microphone but produces no transcript, times out during graceful stop and records `passed=false`. `spikes/voice-input/evidence/windows-20261102/explicit-capture-retest-result.json:2-28 @ 3643a0e`.
