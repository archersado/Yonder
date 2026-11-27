# AD-CU-10 agent-desktop 可信交付与输入来源新机制 Spike

状态：Proposed（仅授权隔离 Spike）；日期：2026-11-17。Architecture Impact：architecture-change（候选 CUA Driver 的交付与输入观察边界）。关联 CU-S7 与 `cu-s7-agent-desktop-trusted-delivery-spike`。期限：2026-11-17 至 2026-11-23，期满按证据 Accepted/Rejected，不自动延长。

## 背景与决策

[AD-CU-07](AD-CU-07-AGENT-DESKTOP-DRIVER-SPIKE.md)和[AD-CU-08](AD-CU-08-AGENT-DESKTOP-V2-DELIVERY-PROOF.md)已按原期限 Rejected，原 Spike 不复活。用户 2026-11-17 授权对两个剩余问题建立新机制 Spike。本决策允许在**全新隔离目录**验证：一，动作从冻结 snapshot 到最终副作用交付不重绑定替代对象；二，真实用户、其他进程注入与当前 Worker 输入具有可信归属且观察器失效会冻结。当前产品仍使用 Accepted trycua 基线；agent-desktop 原生派发和 Gateway 接线保持关闭。

固定新候选上游为 `vercel-labs/agent-desktop@8ffecc1d3d088727f8d84baf4dde0224aab2e8ad`，不跟随 `main`。该 revision 只是可复核输入，不构成安全批准。补丁、Cargo.lock、源码树、样本、工具链、Windows/macOS 制品须分别定版和哈希；不得修改 CU-S4/S5 冻结目录、补丁或既有证据。两平台使用同一逻辑样本，完整继承 [CU-S4 固定 15 样本](../../../../openspec/changes/cu-s4-agent-desktop-driver-spike/sample-catalog.md)的动作、应用、Oracle、时限和零自动重试，不因候选机制缩小范围。

## 阶段与硬门槛

1. **机制筛查：**只读核对新 revision 的 snapshot/ref/dispatch/Observe 调用链、所有 UIA/AX 语义动作及物理输入终端。建立逐动作的“冻结对象 → 最终副作用”交付图，标出重解析、自动重试、focus/坐标路径和可见性边界。逐平台列出用户、当前 Worker、其他注入与未知事件的观察来源和失效信号。缺失终端、不可验证来源或无法稳定构建，直接 Rejected。
2. **受控机制证明：**仅在 Yonder 自建无敏感 fixture 上运行；先验证保留原生对象的语义动作在同窗替换、整窗重建、完整 HWND 复用及 macOS AX 替换时零误投递。物理键鼠动作须另有可验证的**最终目标约束**；前置身份读取、前台租约、事后 Observe 或事件时间相关均不足以证明。若固定必做样本依赖无法约束的物理动作，候选整体 Rejected，不得把该动作改为 `unsupported` 后宣称整体通过。
3. **可信输入归属：**`dwExtraInfo`、`eventSourceUserData`、注入标志、时间窗口和单一低级钩子都不是发送方认证。候选可研究 Yonder 控制的输入 Broker、Windows 受签署约束的虚拟 HID 等 OS 来源，但这只是待证假设；不得安装系统 Driver 或修改权限配置来绕过门禁。必须用独立进程同标记伪造、真实键鼠、当前 Worker、其他注入、钩子丢失、进程崩溃、桌面/会话与权限变化证明零误分、零漏分和可验证的失效冻结。Windows/macOS 缺任一平台机制证据即不通过。
4. **完整样本与独立复核：**只有前两项在同一固定补丁集的双平台受控机制证明通过后，才能修订本 ADR，允许隔离固定应用的真实动作样本；随后运行全部 15 样本及独立 Verification Goal。未获此修订前，原生 `dispatch` 必须返回 `unsupported/not_delivered`。完整样本通过仍不自动授权产品接线，需后继 Accepted ADR 和单独产品 Story。

任一目标误投递、用户输入后继续派发、其他进程输入被认作当前 Worker、观察器失效仍准入、任何动作被自动重试、Worker 清理不能证明而继续派发，均为立即淘汰。无法制造完整 HWND 复用或取得 macOS 原生环境记 `environment_unavailable`，不得记 PASS；期限到而关键证明缺失则 Rejected。

## 边界与证据

仍只允许 Application 拥有任务状态、桌面租约、取消、输入 generation、每步 Observe、`unknown` 和恢复决策；隔离 Supervisor 经继承 stdio JSONL 驱动受监管 Worker。候选不得建立第二任务状态源、额外本地 HTTP/TCP、上游 MCP 或长期双执行栈。Windows/macOS 证据只保存封闭枚举、布尔、计数、耗时和哈希，不记录输入正文、窗口内容、截图或完整 Agent Payload。测试 fixture 的动作仅改变自身无敏感计数，不触达真实应用。

本 Proposed 决策不声称上述两项已有解法。若机制筛查显示物理交付无法满足固定范围，立即停止实现并记录 Rejected；不得以更多合同层绿色测试替代最终交付证明。

2026-11-17 [Windows 自建焦点切换诊断](../../../../docs/specs/epic-CU/story-CU-S7/evidence/windows-focus-delivery-2026-11-17.md)证伪“检查时目标有焦点，随后用全局 `SendInput`”足以锁定最终元素。该结果尚非 agent-desktop Worker 动作或 macOS 证据，但新机制不得把同样的焦点预检包装为目标交付保证。

同日 [固定上游 Rust UIA 保留对象动作样本](../../../../docs/specs/epic-CU/story-CU-S7/evidence/windows-retained-action-2026-11-17.md)显示：自建按钮的旧 NativeHandle 在同窗同 AutomationId 替换后返回 `ActionFailed` 且零误投递；旧 ref 却仍能重新解析到新按钮。该结果支持进一步研究保留原生对象的语义动作路径，不满足整个 `ref_action` 链路或物理动作的准入。Windows 输入来源仍沿用 [独立进程同标记伪造](../../../../docs/specs/epic-CU/story-CU-S5/evidence/windows-raw-input-forged-tag-2026-11-06.md)和[钩子卸载后漏报](../../../../docs/specs/epic-CU/story-CU-S6/evidence/README.md)两项既有反例；新机制尚未提供替代证明。用户确认本机仅做 Windows 测试、暂时没有 Mac 环境，macOS 原生样本记 `environment_unavailable`，不计 PASS。
