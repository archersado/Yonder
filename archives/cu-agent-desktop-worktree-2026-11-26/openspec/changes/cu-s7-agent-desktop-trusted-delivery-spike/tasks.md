# CU-S7 任务

- [x] `AD-CU-10-AGENT-DESKTOP-TRUSTED-DELIVERY-SPIKE.md`：先行固定新候选边界、期限、淘汰条件和旧路线 Rejected 状态
- [x] `docs/specs/epic-CU/story-CU-S7/`：完成三份设计、原始来源与验收映射
- [x] `proposal.md`、`design.md`、`tasks.md`、delta spec：建立 OpenSpec Change
- [x] `sample-definitions-v3.json`：冻结继承的 15 样本、阶段门槛、双平台阈值与哈希
- [x] `spikes/agent-desktop-trusted-delivery/source_gate.py`：固定未修改上游来源与已知调用点，只读拒绝基线
- [x] `probe-windows-focus-delivery.ps1`：在自建窗口证伪焦点预检加全局 `SendInput` 可锁定最终元素的假设
- [x] `probe-windows-retained-invoke.ps1`：记录 WinForms/.NET UIA 未取得 Invoke Pattern 的环境限制；零副作用，不计正式样本
- [x] 固定上游 Windows Adapter 原生局部样本：旧按钮基线 Click 成功；保留 NativeHandle 在同窗同 ID 替换后返回 `ActionFailed`、零误投递；旧 ref 仍重新解析成功
- [ ] `spikes/agent-desktop-trusted-delivery/`：固定新 revision、隔离补丁和 lockfile；来源/制品 manifest 可重现
- [ ] 同目录只读终端图：完整枚举 Windows/macOS snapshot/ref/action/Observe、语义动作、物理动作和 fallback，逐终端记录最终交付约束；缺口立即拒绝
- [ ] Windows/macOS 自建 fixture：同窗替换、整窗重建、完整 HWND 复用/AX 替换、语义与物理动作最终交付证明
- [ ] Windows/macOS 输入观察：真实用户、当前 Worker、其他进程同标记、未知注入、观察器故障/桌面切换/Worker 崩溃，证明零误分/漏分或拒绝
- [ ] 仅前两门槛同一补丁集双平台通过后修订 AD-CU-10，再运行继承的 15 个完整样本
- [x] 创建独立 Verification Goal 的验收与证据映射
- [ ] 非实施者复核来源、原生结果、淘汰门槛和 AD-CU-10 结论；通过后方可 Archive
