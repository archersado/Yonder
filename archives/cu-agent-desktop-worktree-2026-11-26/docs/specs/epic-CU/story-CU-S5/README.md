# CU-S5 agent-desktop v2 交付门禁 Spike

Story: CU-S5
Epic: CU
Status: deferred
OpenSpec: cu-s5-agent-desktop-v2-spike

期限：2026-11-05 至 2026-11-11。

关联 [AD-CU-08](../../../../_bmad-output/planning-artifacts/architecture/architecture-Yonder-2026-09-09/AD-CU-08-AGENT-DESKTOP-V2-DELIVERY-PROOF.md)、[CU-S4](../story-CU-S4/README.md) 与 [OpenSpec Change](../../../../openspec/changes/cu-s5-agent-desktop-v2-spike/)。本 Story 是 CU-S4 的隔离 v2 验证，不表示 v1 已通过；后续仍需独立 Verification Goal 和双平台原生证据。

- [产品需求](product-requirements.md)
- [架构设计](architecture-design.md)
- [视觉与交互设计](visual-interaction-design.md)

当前准入：只读源码/fixture 探针；原生动作和产品接线关闭。Windows/macOS 同一语义，缺平台环境记为 `environment_unavailable`。

2026-11-09 [截止日前门禁审计](evidence/v2-gate-audit-2026-11-09.md)：V2-02/03 未满足，V2-04 保持派发关闭；当时 AD-CU-08 仍为 Proposed，2026-11-11 截止日不变。

2026-11-13 [来源门禁复核](evidence/v2-source-gate-recheck-2026-11-13.md)：固定上游与声明补丁可在临时 Linux 目录重现相同哈希，但原 Windows 工作区隔离源码有两个上游文件反复消失，目录本身不可复用；身份与输入门禁继续失败，原生派发仍关闭。

原截止日已过，AD-CU-08 将 v2 候选判为 Rejected。Story 元数据使用仓库允许的 `deferred` 状态记录停工；独立 Verification Goal 未通过，不归档为 Done。

2026-11-16 [来源门禁复核](evidence/v2-source-gate-recheck-2026-11-16.md)：原 D: 工作区扫描等待磁盘 I/O 后终止；随后 Linux 临时目录重现冻结来源哈希，门禁明确报告身份和输入准入均为 false。已建立[独立 Verification Goal](../../../../openspec/changes/cu-s5-agent-desktop-v2-spike/verification-goal.md)供非实施者复核 Rejected 结论，尚无签署结果。

同日[后继路线筛查](evidence/successor-route-screen-2026-11-16.md)确认固定 15 样本包含物理文本输入、点击与抢占验证，不能通过只保留语义 Click 来复活此候选；目前没有已验证且覆盖原范围的新机制。

[上游后续提交复核](evidence/upstream-head-gap-check-2026-11-16.md)检查了比冻结 revision 更新 25 个提交后的已知关键调用点，仍见引用重新解析、物理输入入口无可信 attempt 归属；该范围内没有解除 v2 的两个硬门槛。

[输入来源接口筛查](evidence/platform-input-provenance-screen-2026-11-16.md)进一步核对 Windows/macOS 官方事件接口：来源类别和附加标记不能认证当前 Worker，Windows 低级钩子可能静默失效，设备过滤样例也尚未覆盖完整归属与双平台门禁。当前没有据此重开候选的机制证据。

[Windows 原生双门槛复核](evidence/windows-native-gates-recheck-2026-11-16.md)在自建窗口重跑同窗替换、512 次 HWND 重建、独立进程同标记输入与观察器故障样本：只读重绑定和同标记伪造复现，钩子卸载但线程存活时漏报；没有最终动作交付证明，原生派发维持关闭。

[Windows 双通道输入对照](evidence/windows-f24-correlation-recheck-2026-11-16.md)进一步确认受控 F24 抬键在正常钩子下被钩子与 Raw Input 各观察一次，主动卸载钩子后仅 Raw Input 观察到；该差异可用于后续失效机制研究，尚不构成持续健康或可信归属证明。
