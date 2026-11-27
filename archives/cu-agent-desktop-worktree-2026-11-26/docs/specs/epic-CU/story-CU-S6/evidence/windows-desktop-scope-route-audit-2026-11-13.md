# Windows `scope=desktop` 路由审计（2026-11-13）

范围：仓库当前协议、Application、产品 Worker、锁定 SDK 的只读输入 schema；未向 SDK 提交桌面动作。

1. Accepted [AD-CU-05](../../../../../_bmad-output/planning-artifacts/architecture/architecture-Yonder-2026-09-09/AD-CU-05-AGENT-COMPUTER-GATEWAY.md) 明确把 SDK 定义的 `scope` 视为动作路由语义，允许透传；`desktop` scope 不注入 PID/window ID。此行为是现有 macOS 产品基线的一部分，不能在 CU-S6 Spike 中悄悄改写。
2. `crates/protocol/src/lib.rs` 的 `safe_sdk_arguments` 禁止 Agent 提交 PID、window ID、element token 等宿主身份字段，但允许 `scope`；现有 `computer_bridge_accepts_sdk_arguments_and_rejects_host_identity` 测试明确接受 `{"scope":"desktop"}`。`sdk_arguments_json` 不再做 scope 限制。
   2026-11-13 运行 `cargo test --locked -p yonder-protocol computer_bridge_accepts_sdk_arguments_and_rejects_host_identity`，该单项测试通过。第一次带 `--exact` 的过滤器运行了 0 项，不作为通过证据。
3. `crates/application/src/computer_use.rs` 在执行前仍取得 `targets.frontmost()` 并传入 `WorkTarget`；它不根据动作 scope 改变准入。`crates/adapters/src/cua_worker.mjs` 第 41–54 行在 `scope=desktop` 时跳过目标 PID/window ID 注入，再调用 SDK 动作。锁定 SDK 的 [Windows 原生输入清单](windows-sdk-target-binding-inventory-2026-11-13.json)显示 `click`、`press_key`、`type_text` 接受 scope。

由此可以确认：**现有桥接允许一个已取得可信前台目标的请求，把动作按 desktop scope 发送给 SDK，而不是把动作参数绑定到该目标窗口。** 这只是路由事实，不证明 SDK 动作会误投递，也不证明其 desktop scope 可以满足 CU-S6 的可信目标条件。

AD-CU-09 条件 1 要求 Windows 只从当前输入桌面的可信前台目标产生可执行目标。Windows 产品准入前必须正式决定：desktop scope 如何满足该条件，或是否按动作类型将其列为 `unsupported`；若改变 AD-CU-05 既有透传语义，先更新架构决策、Story/OpenSpec，再改产品代码。当前既无此决策也无最终交付证据，Windows `ComputerUsePort` 保持关闭。
