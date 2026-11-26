# Historian Q6 — Windows deferral and Spike/product separation

History budget: 10 commits; no PR metadata available.

- **Load-bearing:** `de64a8cb` (2026-09-11, `feat: 初始化 Yonder 架构围栏、E0 验证与任务状态基础实现`) created a formal workspace whose members exclude Spike workspaces. `Cargo.toml:3-4 @ de64a8cb`.
- **Load-bearing:** `7b73851a` (2026-09-18, `feat: 完成 Yonder 桌宠与任务能力`) added desktop/CLI to the product workspace while socket, browser, CUA target and focus were macOS-guarded. This is the earliest located product-code form of Windows deferral. `Cargo.toml:3 @ 7b73851a`; `apps/desktop/src/lib.rs:1,212 @ 7b73851a`.
- `7048c2a5` (2026-09-21, `feat(cx): submit region questions by voice`) introduced the explicit non-macOS voice error stating the Windows Adapter remained in Spike validation. `apps/desktop/src/voice_input.rs:248 @ 7048c2a5`.
- `fa16f602` bound local CLI sessions to Agent identity but did not add Windows transport; `450554d1` added registration/revocation without changing the platform guard.
- **Load-bearing:** `fa976ed7` (2026-11-04, `feat: 整合 Windows 验证修复与证据`) selectively added Windows Named Pipe and trusted ego-lite runtime while leaving CUA macOS-only and voice unavailable. `apps/desktop/src/local_agent_socket.rs:1,138,244 @ fa976ed7`; `apps/desktop/src/lib.rs:106,137,164,212,439,463 @ fa976ed7`; `apps/desktop/src/voice_input.rs:256 @ fa976ed7`.
- `4bf81afb` (2026-11-03) wired bounded Windows region capture into product code; `a981dfb0` (2026-11-04) expanded accepted DPI from 96 to 96/192. `apps/desktop/src/region_capture_windows.rs:77 @ 4bf81afb`; `apps/desktop/src/main.rs:19,531 @ 4bf81afb`; `apps/desktop/src/region_capture_windows.rs:137 @ a981dfb0`.
- The history therefore shows capability-by-capability migration, not a single global Windows switch. It does not contain a deeper reason for prioritizing macOS or deferring CUA/voice; that reason cannot be inferred from the inspected commits.
- `3643a0e5` (2026-11-04) adds a Windows SkyDriver validation document but no allowed product-path code change; the product CUA guards remain those from `fa976ed7`.
