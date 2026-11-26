---
title: 'Codebase research: Windows capability verification'
type: codebase
ask: |-
  盘点当前提交中 Windows 能力链的实际产品装配、原生验证与未闭环边界。
repository: '/mnt/d/workspace/yonder'
commit: '3643a0e5f77c584c81eb4849aaf622b7fdd94cce'
branch: 'story/cu-s2-windows-skydriver-validation'
status: complete
validation: 'normal'
claims:
  verified: 16
created: '2026-11-04'
updated: '2026-11-04'
---

# Codebase research: Windows capability verification

## 当前结论

- **已进入 Windows 产品链：** 本地 Agent Named Pipe/Gateway、Agent 登记与鉴权、BUA 执行与呈现已经有正式产品接线和原生证据。（`apps/desktop/src/local_agent_socket.rs:38-40 (LOCAL_PIPE_NAME) @ 3643a0e`；`apps/desktop/evidence/bu-s2-windows-20261025/result.json:2-34 (result) @ 3643a0e`）
- **已实现但产品证据未闭环：** 圈选截图已接入 Windows 产品组合根并形成 PNG Agent attachment，但现有证据没有在同一次运行中闭合“真实圈选 → 截图 → 当前 Agent 收到图片”。（`apps/desktop/src/main.rs:504-545 (capture_region_selection) @ 3643a0e`；`crates/application/src/agent_input.rs:67-98 (submit_selection) @ 3643a0e`）
- **尚未装配到 Windows 产品链：** CUA 在 Windows 没有 Runtime/target 注入；Command 和 File 没有产品请求面；Document 只有 Port 与 OOXML Adapter；Windows 原生上下文、Recording、语音识别和 Jev 快脑执行仍未形成产品链。（`apps/desktop/src/lib.rs:439-468 (TaskHost::query_session) @ 3643a0e`；`crates/protocol/src/lib.rs:464-560 (Request) @ 3643a0e`；`apps/desktop/src/voice_input.rs:248-257 (start_native) @ 3643a0e`；`spikes/jev-ultrafast/README.md:1-34 (EX-S1 Jev Ultrafast isolated probe) @ 3643a0e`）
- **仅有组件或宿主级证明：** SQLite/Outbox/recovery、Credential Manager、Command/File/OOXML、原生上下文与 CUA 均存在不同程度的库测试或 Spike 证据，但不能外推为打包 Windows 产品 E2E。（`apps/desktop/src/lib.rs:764-810 (host_locks_recovers) @ 3643a0e`；`spikes/cua-driver-comparison/RESULTS.md:31-74 (Windows) @ 3643a0e`）

## Where the answers meet

`TaskHost::open` 同时连接问题 1 和 4：它决定 SQLite/恢复是否可用，也决定 Browser/CUA Runtime 是否能进入产品；打开失败被桌面启动收敛为无宿主，而恢复失败发生在 Runtime 注入之前。（`apps/desktop/src/lib.rs:177-248 (TaskHost::open) @ 3643a0e`）

`TaskHost::query_session` 同时连接问题 1 和 2：Windows Named Pipe 已经进入统一 Gateway，但实际能力由此处传入的 Port 决定；Browser 可注入，Computer/targets 为 `None`。（`apps/desktop/src/lib.rs:427-480 (TaskHost::query_session) @ 3643a0e`）

Agent input transport 同时连接问题 1 和 3：同一 Windows Named Pipe 既承载 Gateway 请求，也在会话声明相应 offered capability 后承载圈选截图附件；存在 socket 并不意味着当前已有可接收附件的 Agent 会话。（`apps/desktop/src/local_agent_socket.rs:216-372 (exchange) @ 3643a0e`）

## Questions

1. Windows 桌面启动时，本地 Agent 接入、Gateway、任务控制和能力发现实际上如何装配？
2. CUA、BUA、Command、File、Document 各执行链在 Windows 上分别接到了哪一层，在哪里返回 unavailable 或尚未装配？
3. 圈选截图、原生上下文、Recording、语音/附件输入在 Windows 上有哪些真实产品入口与原生实现？
4. SQLite/Outbox、Credential、Jev/快脑和恢复语义有哪些 Windows 集成测试，哪些只有库级或其他平台证据？
5. Windows 原生/E2E 探针实际证明了哪些链路；哪些仅证明隔离组件，没有证明正式 Yonder 产品链？
6. “Windows 暂缓”和“Spike 通过但产品未接线”这两种模式是何时进入历史的？

## 1. Windows 桌面启动时，本地 Agent 接入、Gateway、任务控制和能力发现实际上如何装配？

Windows 正式桌面进程已经具备本地 Agent 产品入口。Tauri `setup` 打开一个共享 `TaskHost`，随后启动固定名称 `com.yonder.desktop.agent` 的 namespaced local socket；首帧必须是未过期的 `gateway.hello`，连接从首帧绑定 `agent_id`，并在后续请求中持续校验该身份。`TaskHost::open(...).ok()` 会把存储打开失败收敛为无宿主状态，因此 Named Pipe 可能仍在监听，而业务请求返回“本地 Gateway 不可用”。（`apps/desktop/src/main.rs:1257-1271 (main) @ 3643a0e`；`apps/desktop/src/local_agent_socket.rs:38-40 (LOCAL_PIPE_NAME) @ 3643a0e`；`apps/desktop/src/local_agent_socket.rs:216-249 (exchange) @ 3643a0e`；`apps/desktop/src/local_agent_socket.rs:284-293 (exchange) @ 3643a0e`）

Agent 必须先由桌面 Agent 管理界面登记并保持 enabled；首次 hello 也必须通过写授权校验，disabled/revoked Agent 无法建立可用写会话。Windows 会话把可选 Browser Port 注入 Gateway，但明确传入 `computer=None`、`targets=None`。（`crates/application/src/gateway.rs:30-45 (is_agent_write_request) @ 3643a0e`；`crates/application/src/gateway.rs:417-437 (GatewaySession::handle_encoded_with_runtimes) @ 3643a0e`；`apps/desktop/src/lib.rs:427-480 (TaskHost::query_session) @ 3643a0e`）

能力发现由 hello 动态计算，取决于协议版本、存储、Agent 身份和运行时 Port。Windows Browser 可以是 `available` 或 `dependency_missing`；Computer 会在新协议中出现，但因没有 CUA/目标 Port 而是 `dependency_missing`。CLI 的 MCP `tools/list` 没有消费这份动态能力表，而是始终列出 `browser_execute` 和 `computer_step`，所以“工具可见”不能证明 Windows 上可执行。（`crates/application/src/gateway.rs:941-987 (handle) @ 3643a0e`；`crates/application/src/gateway.rs:1119-1156 (handle) @ 3643a0e`；`apps/yonder-cli/src/main.rs:82-109 (gateway) @ 3643a0e`；`apps/yonder-cli/src/main.rs:402-419 (tools) @ 3643a0e`；`apps/yonder-cli/src/main.rs:420-450 (handle) @ 3643a0e`）

任务控制的库级语义存在：Created 任务走 pending cancel；running 任务登记 pause/cancel/takeover 并等待执行边界确认。Windows 本地用户暂停可以调用 stop-at-boundary，但 Agent 结果后的 takeover/focus 补偿分支仍是 macOS-only。（`crates/application/src/lib.rs:652-679 (cancel_pending) @ 3643a0e`；`crates/application/src/lib.rs:747-771 (stop_at_boundary) @ 3643a0e`；`crates/application/src/lib.rs:772-825 (request_control) @ 3643a0e`；`apps/desktop/src/lib.rs:280-304 (pause_desktop_for_user) @ 3643a0e`；`apps/desktop/src/lib.rs:305-375 (query) @ 3643a0e`）

## 2. CUA、BUA、Command、File、Document 各执行链在 Windows 上分别接到了哪一层，在哪里返回 unavailable 或尚未装配？

| 链路 | 当前 Windows 落点 | 不可用边界 |
|---|---|---|
| BUA | 已贯通 MCP → Gateway → Application → `EgoLiteBridge` → 正式 Windows 证据 | 找不到可信 ego-lite、PowerShell/import/spawn 失败时为 dependency unavailable/unknown。（`apps/desktop/src/lib.rs:106-154 (ego_browser_path) @ 3643a0e`；`crates/adapters/src/ego_lite.rs:40-88 (new) @ 3643a0e`；`crates/adapters/src/ego_lite.rs:89-139 (run) @ 3643a0e`；`apps/desktop/evidence/ds-s1-windows-20261029/native-bua-success-result.json:2-21 (result) @ 3643a0e`） |
| CUA | 协议、CLI、Gateway、通用 `CuaWorker` 均存在 | Windows `TaskHost` 不构造 CUA 或目标解析器，hello 为 `dependency_missing`，请求在执行前失败。（`apps/desktop/src/lib.rs:157-171 (TaskHost) @ 3643a0e`；`apps/desktop/src/lib.rs:212-245 (TaskHost::open) @ 3643a0e`；`apps/desktop/src/lib.rs:439-468 (TaskHost::query_session) @ 3643a0e`） |
| Command | 没有产品 Port、协议请求、Gateway 分支或 MCP tool | 没有请求面，因此不是“执行后 unavailable”。（`crates/protocol/src/lib.rs:17-40 (Capability) @ 3643a0e`；`apps/yonder-cli/src/main.rs:402-419 (tools) @ 3643a0e`） |
| File | 没有产品 Port、协议请求、Gateway 分支或 MCP tool | 同 Command。（`crates/protocol/src/lib.rs:464-560 (Request) @ 3643a0e`；`apps/yonder-cli/src/main.rs:402-419 (tools) @ 3643a0e`） |
| Document | 已有 `DocumentPort` 与纯 Rust OOXML Adapter | `TaskHost`、协议、Gateway 和 MCP 都未装配，因此停在 Adapter。（`crates/application/src/document.rs:41-52 (DocumentPort) @ 3643a0e`；`crates/adapters/src/document.rs:201-273 (DocumentPort for OoxmlDocumentAdapter) @ 3643a0e`；`apps/desktop/src/lib.rs:157-175 (TaskHost) @ 3643a0e`） |

正式 Windows BUA 证据覆盖 Named Pipe、任务、ego-lite 生命周期、Observe、事件、完成、重启持久化和 Task Space UI，并明确记录 `cua_executed=false`。（`apps/desktop/evidence/bu-s2-windows-20261025/result.json:2-34 (result) @ 3643a0e`）

## 3. 圈选截图、原生上下文、Recording、语音/附件输入在 Windows 上有哪些真实产品入口与原生实现？

圈选截图已经进入产品组合根：桌宠/托盘入口暂停桌面任务，选择层把 CSS 坐标映射为物理区域，Windows Graphics Capture/D3D11 产生临时 PNG，然后通过当前本地 Agent 会话发送附件。失败会进入文字-only review，而不是伪造图片成功。（`apps/desktop/ui/pet.js:164-165 (regionTrigger) @ 3643a0e`；`apps/desktop/src/main.rs:373-398 (region_preview_open) @ 3643a0e`；`apps/desktop/src/main.rs:504-545 (capture_region_selection) @ 3643a0e`；`apps/desktop/src/main.rs:546-583 (submit_region_selection) @ 3643a0e`；`apps/desktop/src/region_capture_windows.rs:77-169 (capture_region) @ 3643a0e`；`apps/desktop/src/region_capture_windows.rs:170-292 (read_frame) @ 3643a0e`）

附件产品入口目前仅是圈选生成的 PNG，不是通用文件附件选择器；会话必须声明附件能力，传输按 begin/chunk/finish/input 四阶段确认。（`crates/application/src/agent_input.rs:67-98 (submit_selection) @ 3643a0e`；`apps/desktop/src/agent_input.rs:195-234 (deliver_selection) @ 3643a0e`；`apps/desktop/src/agent_input.rs:235-258 (active_sink) @ 3643a0e`；`apps/desktop/src/local_agent_socket.rs:324-372 (registered delivery loop) @ 3643a0e`）

Windows 语音有真实 UI 入口，但 `start_native` 明确返回“原生 Adapter 仍在 Spike 验证中”；它是产品级显式降级，不是原生语音链。（`apps/desktop/src/main.rs:878-910 (voice_input_start) @ 3643a0e`；`apps/desktop/src/main.rs:911-943 (voice_input_stop) @ 3643a0e`；`apps/desktop/src/voice_input.rs:129-149 (start) @ 3643a0e`；`apps/desktop/src/voice_input.rs:248-257 (start_native) @ 3643a0e`）

Windows 产品代码没有来源应用或原生上下文采集能力，非 macOS 分支返回 `None`；Recording 与 Windows 原生上下文只存在于 Native Messaging/Hook Spike，没有组合根、命令、持久化或产品 UI。产品中的 `recording` 只是展示状态字符串。（`apps/desktop/src/main.rs:311-325 (current_source_application) @ 3643a0e`；`apps/desktop/src/main.rs:326-353 (display_region_preview) @ 3643a0e`；`spikes/windows-context-native-messaging/RESULTS.md:5-22 (已通过) @ 3643a0e`；`apps/desktop/src/main.rs:708-736 (pet_idle_diagnostic) @ 3643a0e`）

现有产品证据证明语音降级，以及合成 `WM_DISPLAYCHANGE` 后的清理行为；它没有证明物理显示变化、产品圈选截图实际送达 Agent、Windows 原生上下文或 Recording。（`apps/desktop/evidence/vi-s1-windows-20261024/fallback-result.json:1 (result) @ 3643a0e`；`apps/desktop/evidence/cx-s2-display-change-windows-20261101/synthetic-display-notification-result.json:2-17 (result) @ 3643a0e`）

## 4. SQLite/Outbox、Credential、Jev/快脑和恢复语义有哪些 Windows 集成测试，哪些只有库级或其他平台证据？

状态、事件和 Outbox 的同事务提交、失败回滚与 running→interrupted 恢复在平台中立 Rust 测试中覆盖，并由 Windows CI 的 workspace job 执行。`TaskHost::open` 使用未加密 SQLite，并在注入 Runtime 前循环恢复 running 任务；Windows CI 还运行了真实 `TaskHost` 的宿主级恢复测试。（`.github/workflows/architecture.yml:13-19 (workspace) @ 3643a0e`；`.github/workflows/architecture.yml:44-47 (workspace) @ 3643a0e`；`crates/adapters/src/task_store.rs:2349-2402 (commit) @ 3643a0e`；`crates/adapters/src/task_store.rs:3231-3315 (unencrypted_storage) @ 3643a0e`；`apps/desktop/src/lib.rs:764-810 (host_locks_recovers) @ 3643a0e`）

这些不是打包桌面产品的重启恢复 E2E。现有 Windows BU-S2 在重启前已完成 Browser 任务，只证明完成态引用持久化；Task Space 中展示 interrupted 也没有证明状态由本次重启生成。（`apps/desktop/evidence/bu-s2-windows-20261025/verify-windows.ps1:169-183 (verification flow) @ 3643a0e`；`apps/desktop/evidence/ds-s2-windows-20261101/native-task-space-result.json:1-27 (result) @ 3643a0e`；`apps/desktop/evidence/ds-s2-windows-20261101/native-task-space-result.json:120-152 (result) @ 3643a0e`）

Credential Manager 只有独立加密存储 Spike 证据；产品组合根明确使用 `open_unencrypted`，没有产品 Credential 接线。Windows CI 对 Jev 的覆盖仅包括配置校验和 SQLite 单行往返；原生配置 UI 证据来自 macOS，Jev ultrafast 没有入库的 Windows 结果，也未接入 Gateway、SQLite 或真实任务。（`spikes/encrypted-context-storage/credential-manager.ps1:7-62 (CredentialProbe) @ 3643a0e`；`apps/desktop/src/lib.rs:193-206 (open) @ 3643a0e`；`crates/application/src/jev_config.rs:58-84 (validate) @ 3643a0e`；`crates/application/src/jev_config.rs:85-115 (tests) @ 3643a0e`；`spikes/jev-ultrafast/README.md:1-34 (EX-S1 Jev Ultrafast isolated probe) @ 3643a0e`）

## 5. Windows 原生/E2E 探针实际证明了哪些链路；哪些仅证明隔离组件，没有证明正式 Yonder 产品链？

产品级 Windows 证据集中在三类：Agent 登记/鉴权/撤权与重启持久化、BUA 正式执行链、以及正式桌面消费 BUA 状态并驱动桌宠展示。它们都明确没有执行 CUA。（`apps/desktop/evidence/ag-s6-agent-registration-windows-20261101/native-agent-registration-result.json:2-9 (result) @ 3643a0e`；`apps/desktop/evidence/ag-s6-agent-registration-windows-20261101/native-agent-registration-result.json:56-74 (result) @ 3643a0e`；`apps/desktop/evidence/bu-s2-windows-20261025/result.json:2-34 (result) @ 3643a0e`；`apps/desktop/evidence/ds-s1-windows-20261101/native-bua-presentation-latency-result.json:2-72 (result) @ 3643a0e`）

其余主要是组件或 Spike：

- CUA 证明 SDK 直接调用下的部分动作、Observe、UIPI fail-closed 和恢复，但不证明 Gateway/Application/任务/UI 全链。（`spikes/cua-driver-comparison/RESULTS.md:12-15 (结论) @ 3643a0e`；`spikes/cua-driver-comparison/RESULTS.md:31-74 (Windows) @ 3643a0e`）
- Command、File identity、OOXML 分别证明 Job Object、文件身份/锁/原子替换、Office 可重开，但没有产品请求与任务链。（`spikes/command-executor/evidence/windows-20261023/result.json:1 (result) @ 3643a0e`；`spikes/file-identity/evidence/windows-20261024/result.json:1 (result) @ 3643a0e`；`spikes/ooxml-adapter-comparison/evidence/windows-20261023/office-result-retry.json:1 (result) @ 3643a0e`）
- Region-capture 探针证明 200% DPI、负坐标、颜色和清理，但证据 provenance 是 `working-tree`，且探针本身不证明产品选择→附件→Agent 送达。（`spikes/region-capture/evidence/windows-20261104/result.json:2-98 (result) @ 3643a0e`）
- Context/Recording 和加密存储证明原生技术组合，不证明产品 Adapter/任务链。（`spikes/windows-context-native-messaging/RESULTS.md:5-22 (已通过) @ 3643a0e`；`spikes/encrypted-context-storage/RESULTS.md:5-32 (已通过) @ 3643a0e`）
- Windows 语音探针打开了麦克风，但没有转写，Graceful Stop 超时并记录 `passed=false`。（`spikes/voice-input/evidence/windows-20261102/explicit-capture-retest-result.json:2-28 (result) @ 3643a0e`）

## 6. “Windows 暂缓”和“Spike 通过但产品未接线”这两种模式是何时进入历史的？

`de64a8cb`（2026-09-11）建立了正式 workspace 与 Spike workspace 的结构分离。`7b73851a`（2026-09-18）把桌面和 CLI 加入正式 workspace，但运行时组合根仍由 macOS guard 控制，这是本次历史预算内最早的产品代码级 Windows 暂缓。`7048c2a5`（2026-09-21）首次把语音的非 macOS 分支明确写为“Windows Adapter 仍在 Spike 验证中”。（`de64a8cb "feat: 初始化 Yonder 架构围栏、E0 验证与任务状态基础实现"`；`7b73851a "feat: 完成 Yonder 桌宠与任务能力"`；`7048c2a5 "feat(cx): submit region questions by voice"`）

`fa976ed7`（2026-11-04）不是整体解除 Windows 暂缓，而是选择性接入 Named Pipe 与 ego-lite，同时保留 CUA macOS-only 和语音 fallback。相反，`4bf81afb`（2026-11-03）把 Windows region capture 接入产品，`a981dfb0`（2026-11-04）再扩到 192 DPI；历史显示的是能力逐项从 Spike/暂缓进入产品，不是一个全局 Windows 开关。（`fa976ed7 "feat: 整合 Windows 验证修复与证据"`；`4bf81afb "feat(desktop): support bounded Windows region capture"`；`a981dfb0 "feat(desktop): support Windows 200 percent region capture"`）

检查到的提交没有记录“为什么必须先 macOS”或“为什么 CUA/语音延期”的更深原因；该原因不能由当前历史预算推断。

## Prior documents

当前输出目录中没有同主题的既有研究运行。仓库存在架构决策记录，但本次按代码库研究防火墙不把 `_bmad-output/`、Story 或 OpenSpec 当作实现事实来源。

## Open questions

- Windows Named Pipe 是否具有仅当前用户可访问的显式 DACL？当前生产调用点没有找到安全描述符配置；下一次研究应追踪 `interprocess` 在 Windows 的默认 ACL 与实际管道安全描述符。
- Windows 产品圈选的“真实截图 → 附件 → 当前 Agent 接收”是否有一份绑定提交哈希的原生 E2E？当前找到的产品证据与独立像素证据没有闭合到同一条运行记录。
- 物理显示器变更、Windows 应用切换、产品 Recording、原生上下文和语音清理是否有未纳入本次 15 文件预算的后续证据？
