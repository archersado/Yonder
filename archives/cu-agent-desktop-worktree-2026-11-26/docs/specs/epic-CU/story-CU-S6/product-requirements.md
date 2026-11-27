# CU-S6 产品需求

## 问题与目标

Windows CUA 的 Driver 独立探针已通过部分普通权限动作，但正式产品缺可信目标与输入抢占责任链。本 Spike 的目标是证明或否定这条接线的安全前提，不以只读候选冒充可执行能力。

## 范围与非目标

- 原始需求：[产品简报](../../../../_bmad-output/planning-artifacts/briefs/brief-Yonder-2026-09-09/brief.md)“MVP 主干链路”“两条执行路径”“MVP 成功标准”要求 Windows/macOS 本地 CUA、逐步验证和用户接管；[补充材料](../../../../_bmad-output/planning-artifacts/briefs/brief-Yonder-2026-09-09/addendum.md)“执行原则”“验证方案”要求双平台黑盒证据。
- 后续用户变更：2026-11-09 明确要求推进剩余验证第 2 项 CU-S5 与第 3 项 Windows CUA 产品闭环。
- 架构约束：AD-CU-05 当前 Windows `dependency_missing`；AD-CU-09 仅批准准入 Spike；AD-CU-07/08 的 agent-desktop 候选不得成为产品第二执行栈。
- 待审设计建议：复用 trycua 0.25.0 与已有 Node Worker，优先验证 Windows 可信前台目标和独立输入观察，不在本 Story 直接修改产品 Gateway。

本 Story 只运行隔离探针和双平台样本，不修改产品 Gateway、任务协议、SQLite 或正式桌面组合根，不接入 CU-S5 的 agent-desktop 候选。

## 验收条件

| ID | 可观察验收 | 来源 |
|---|---|---|
| WIN-CUA-01 | Windows 非 Yonder、可见、当前输入桌面唯一窗口能产生稳定且可复核的只读目标；目标切换/销毁/权限变化拒绝。 | 产品简报“两条执行路径”；AD-CU-09 条件 1 |
| WIN-CUA-02 | 真实用户、其他注入、当前 Worker 输入和 observer 故障用统一样本分类；不确定时拒绝，用户输入后零新增派发。 | 补充材料“执行原则、验证方案”；AD-CU-09 条件 2 |
| WIN-CUA-03 | 双平台产品任务闭环与失败语义、普通权限/高完整性、打包来源经独立验证；未通过前 Windows `computer.step` 不可执行。 | 产品简报“MVP 成功标准”；AD-CU-09 条件 3/4 |

截止日 2026-11-16；缺环境、未覆盖样本和未知来源不得判通过。通过后新建产品 Apply Story；本 Story 不等同于产品 Done。

Windows 固定样本中的记事本和文件资源管理器必须保留。独立 fixture 预启动应用可用于验证窗口动作和任务闭环，但不能计为 Windows CUA `launch_app` 通过；若 Agent 发起应用启动属于目标 MVP 流程，该能力须另有验收证据。`scope=desktop` 与无窗口目标字段的动作目前均不能凭可信前台候选证明安全交付，详见[待审作用域方案](evidence/windows-action-scope-admission-proposal-2026-11-13.md)。这不削减原始双平台 CUA 需求。

## 验收映射

原始需求映射 WIN-CUA-01～03；后续用户变更映射全部三项；AD-CU-05/09 的架构约束映射 WIN-CUA-02/03。只读前台目标探针只覆盖 WIN-CUA-01 的基础候选子集。
