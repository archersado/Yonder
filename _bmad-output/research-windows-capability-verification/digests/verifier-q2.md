# Q2 独立验证摘要

- `ref=4` — `verified`
  - 引用：`apps/desktop/src/lib.rs:98-128,157-175,209-211,231-248,428-480 (ego_browser_path, TaskHost, TaskHost::query_session) @ 3643a0e`；`apps/desktop/evidence/bu-s2-windows-20261025/verify-windows.ps1:33-96,139-200 (Start-OwnedDesktop, Open-Session, Windows BUA native verification) @ 3643a0e`；`apps/desktop/evidence/bu-s2-windows-20261025/result.json:2-34 (result) @ 3643a0e`
  - Windows 产品组合根发现 ego-lite、构造 `EgoLiteBridge` 并注入 Gateway；原生脚本启动桌面后经 Named Pipe 执行 BUA 并记录通过。
- `ref=5` — `verified`
  - 引用：`apps/desktop/src/lib.rs:157-175,179-248,428-480 (TaskHost, TaskHost::open, TaskHost::query_session) @ 3643a0e`；`crates/adapters/src/cua.rs:54-104,326-379 (CuaWorker, ComputerUsePort for CuaWorker) @ 3643a0e`；`crates/protocol/src/lib.rs:17-40,435-450,464-487 (Capability, ComputerStepParams, Request) @ 3643a0e`
  - 协议和通用 `CuaWorker` 存在；桌面 CUA 字段、初始化和注入均仅在 macOS 编译，Windows 向 Gateway 传入 `computer=None`、`targets=None`。
- `ref=6` — `verified`
  - 引用：`crates/protocol/src/lib.rs:17-40,464-586 (Capability, Request) @ 3643a0e`；`crates/application/src/document.rs:41-52 (DocumentPort) @ 3643a0e`；`crates/adapters/src/document.rs:24,201-235 (OoxmlDocumentAdapter, DocumentPort for OoxmlDocumentAdapter) @ 3643a0e`
  - 协议没有 Command、File、Document 请求面；Document 仅有 Application Port 与 OOXML Adapter，未接 Gateway 或桌面组合根。
