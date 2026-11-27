# CU-S7 agent-desktop 可信交付与输入来源新机制 Spike

Story: CU-S7
Epic: CU
Status: ready
Architecture Decision: Proposed AD-CU-10
OpenSpec: cu-s7-agent-desktop-trusted-delivery-spike

期限：2026-11-17 至 2026-11-23。关联 [AD-CU-10](../../../../_bmad-output/planning-artifacts/architecture/architecture-Yonder-2026-09-09/AD-CU-10-AGENT-DESKTOP-TRUSTED-DELIVERY-SPIKE.md)、[OpenSpec Change](../../../../openspec/changes/cu-s7-agent-desktop-trusted-delivery-spike/)、[CU-S4 固定样本](../../../../openspec/changes/cu-s4-agent-desktop-driver-spike/sample-catalog.md)与 [CU-S5 淘汰证据](../story-CU-S5/README.md)。这是新候选的限时机制验证，不恢复 CU-S4/S5 的 Rejected 准入。

## 三份设计

- [产品需求](product-requirements.md)
- [架构设计](architecture-design.md)
- [视觉与交互设计](visual-interaction-design.md)

设计审阅：2026-11-17 已核对原始需求、用户新授权、AD-CU-07/08 淘汰边界与 15 个固定样本的验收映射；技术假设保留为待证，不计作已通过。当前准入仅限固定来源核对、只读调用链与自建 fixture 机制证明。产品 Adapter/Gateway、真实应用动作和 agent-desktop 原生派发保持关闭；后续任何真实应用动作阶段按 AD-CU-10 先修订 ADR。

2026-11-17 [固定来源与只读缺口基线](evidence/source-gate-baseline-2026-11-17.md)验证新上游 commit、Git tree、锁文件与样本哈希；未修改来源仍有动作重解析和无可信输入归属，门禁退出码 2。已建立[独立 Verification Goal](../../../../openspec/changes/cu-s7-agent-desktop-trusted-delivery-spike/verification-goal.md)，待非实施者复核；目前没有新机制补丁或双平台原生证明。

同日 [Windows 自建输入框交付诊断](evidence/windows-focus-delivery-2026-11-17.md)证伪“先确认目标焦点、再用 `SendInput`”足以锁定最终元素的假设：目标检查通过后焦点转到诱饵，受控字符进入诱饵。该结果不是 agent-desktop Worker 动作样本，不解除任何派发门槛。

[WinForms UIA 保留对象探针](evidence/windows-retained-invoke-unavailable-2026-11-17.md)在读取旧按钮 `InvokePattern` 时即退出；该环境的 .NET UIA 将其识别为 `Pane`。未发生点击或替换，不计作保留对象机制的通过/失败样本。

[固定上游 Rust UIA 保留对象样本](evidence/windows-retained-action-2026-11-17.md)使用 agent-desktop Windows Adapter 完成基线点击；同窗同 ID 替换后，旧 NativeHandle 动作返回 `ActionFailed` 且未点击新按钮。旧 ref 仍能重新解析到替代按钮，所以局部对象保留可行，现有完整链路依然未获准入。

用户确认本机只做 Windows 测试，当前没有 Mac 环境。CU-S7 的 macOS 原生样本记录为 `environment_unavailable`，不计 PASS；Windows 机制筛查继续进行。双平台完整验收条件保持不变。

输入来源门槛尚无新解法：当前固定上游的已知 Windows `SendInput` 入口使用 `dwExtraInfo: 0`；既有[独立进程同标记伪造](../story-CU-S5/evidence/windows-raw-input-forged-tag-2026-11-06.md)与[观察器钩子卸载后漏报](../story-CU-S6/evidence/README.md)反例仍适用，不能把普通注入标记或观察线程存活当作可信准入。
