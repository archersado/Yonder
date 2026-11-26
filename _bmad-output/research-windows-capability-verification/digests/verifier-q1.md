# Q1 独立验证摘要

- `ref=1` — `verified`
  - 引用：`apps/desktop/src/main.rs:1230-1271 (main) @ 3643a0e`；`apps/desktop/src/local_agent_socket.rs:97-186 (Server::start) @ 3643a0e`；`apps/desktop/src/local_agent_socket.rs:216-250 (exchange) @ 3643a0e`
  - Windows 正式 Tauri 组合根调用并托管 `Server::start`；Windows 分支创建 namespaced listener。`exchange` 强制首帧解析 Agent 身份，并据此创建 `GatewaySession`。
- `ref=2` — `verified`
  - 引用：`apps/desktop/src/lib.rs:427-480 (TaskHost::query_session) @ 3643a0e`
  - Windows 可从 `self.browser` 动态生成 Browser Port；Computer 与 targets 仅在 macOS 装配，非 macOS 明确为 `None`。
- `ref=3` — `verified`
  - 引用：`apps/yonder-cli/src/main.rs:82-109 (gateway) @ 3643a0e`；`apps/yonder-cli/src/main.rs:402-450 (tools, handle) @ 3643a0e`；`crates/application/src/gateway.rs:399-416 (GatewaySession::handle_encoded_with_runtimes) @ 3643a0e`；`crates/application/src/gateway.rs:1119-1156 (GatewaySession::handle) @ 3643a0e`
  - MCP `tools/list` 无条件返回含 `computer_step` 的静态工具表；实际能力由 Gateway 握手按运行时 Port 动态判定。
