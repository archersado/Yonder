# CU-S7 架构设计：隔离机制与决策门禁

## 边界与依赖

新 Spike 独立于 CU-S4/S5，使用固定 `agent-desktop@8ffecc1d3d088727f8d84baf4dde0224aab2e8ad`。候选仍处于受监管 Worker 内，Host/Supervisor 使用继承 stdio JSONL；Application 独占任务状态、桌面租约、输入 generation、取消、deadline、逐步 Observe、`unknown` 与恢复。Spike 不向产品 Adapter、Gateway、Domain、协议或数据库添加依赖。Windows/macOS 使用同一逻辑动作、谓词和 Oracle，平台实现只承担原生机制差异。

## 状态与契约

隔离 Supervisor 只接受固定版本和哈希一致的来源；阶段为 `read_only`、`controlled_fixture`、`full_samples_pending_adr`。每阶段输出封闭裁决与证据哈希。`read_only` 和未通过的 `controlled_fixture` 不产生产品动作许可；受控 fixture 动作也只能改变自有计数。Agent Gateway 和产品 ComputerUse Port 的既有协议与状态语义不变。

## 四级门禁

1. **来源与调用链：**固定 SHA、补丁、锁文件、源码树、样本和工具链；只读审计 snapshot/ref/action/Observe 的所有终端。建立每个动作的 `snapshot_object → retained_object → terminal → side_effect` 证据链。任何未列举 fallback、自动 re-resolve/auto-wait/retry 或未经约束的 focus/坐标/键鼠终端即失败。源码字符串检查只能指示缺口，不能单独证明最终交付。
2. **目标机制：**在 Worker 内保留原生元素和窗口对象并将动作终端直连保留对象，是待证假设。Windows 对每个支持的 UIA Pattern、macOS 对每个 AX Action 需以自建 fixture 的副作用计数证明元素替换后旧对象不转投新对象。对物理输入必须找到 OS 层最终目标约束或逐动作拒绝；固定样本依赖被拒绝动作时，候选整体淘汰。前置/后置身份采样、RuntimeId 相等和普通前台租约不能替代交付证据。
3. **输入来源机制：**Host 独立观察真实键鼠、当前 Worker、其他进程和未知事件；只以可验证的来源事实认证当前 `attempt_id + worker_instance_id`，对其他/未知/丢失递增 generation 并冻结。Windows Raw Input、低级钩子、可能的受签署约束输入 Broker/虚拟 HID 与 macOS Event Tap/其他系统来源仅作候选，须分别验证覆盖、不可伪造归属和健康失效。发送方可设置的 `dwExtraInfo`/`eventSourceUserData` 不是认证。必须在 observer 失效、Worker 崩溃、桌面/会话/权限变化时先冻结后派发；无法证明则 `observer_ready=false`。
4. **动作与产品：**阶段 1 可做纯只读探针；阶段 2 仅在自建无敏感 fixture 上做 AD-CU-10 允许的受控动作。通过同一固定补丁集的双平台机制样本并修订 ADR 前，不跑真实应用、不接产品、不开放原生 dispatch。随后仍须运行继承的全部 15 样本及独立 Verification Goal；通过不自动接产品。

## 错误、数据与证据

封闭结果为 `source_mismatch`、`delivery_unproven`、`input_unattributed`、`observer_lost`、`environment_unavailable`、`rejected`、`gate_passed`。任何副作用可能已交付但结果不明，必须 `unknown` 且零自动重试；阶段 1/未准入阶段返回 `unsupported/not_delivered`。若 Worker 停止后清理仅为 `Unproven`，全局 quarantine，不允许下一动作。证据不含文本、截图、完整窗口树、Agent Payload、完整命令输出；只保留封闭状态、布尔、计数、耗时、哈希与样本版本。

## 失败与验证

任一来源不符、终端未覆盖、目标误投递、输入误分、观察器失效后仍准入或 Worker 清理无法证明时拒绝并冻结。双平台同一补丁集、固定样本、独立 Verification Goal 是结论前置条件；未取得 macOS 原生环境或完整 HWND 复用样本时标记 `environment_unavailable`，不能用 Windows 单平台结果判通过。

## 验证顺序与淘汰

2026-11-17 至 2026-11-23：先固定来源和全终端图，再对 Windows/macOS 相同 fixture 语义验证目标对象与输入来源；任一物理交付不能满足固定范围、伪造输入被误认当前 Worker、观察器失效仍准入或缺平台原生环境，按 AD-CU-10 判拒绝或未验证，不扩大测试。不得以更多 mock 协议测试代替原生最终交付。每份机制补丁单独记录 patch/source/lock/制品哈希；独立 Verification Goal 复核后再更新 ADR。
