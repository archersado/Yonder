# Verification Goal：CU-S7 新机制 Spike 独立复核

状态：待非实施者独立验证；当前门槛未通过。本文件定义目标与证据边界，不是 PASS 签署，不授权原生派发、真实应用动作或产品接线。

2026-11-17 用户确认本机仅做 Windows 测试且暂无 Mac 环境。macOS 原生证据当前为 `environment_unavailable`；验证者不得把 Windows 结果外推为双平台 PASS。

## 对象与验收

复核 [CU-S7 产品需求](../../../docs/specs/epic-CU/story-CU-S7/product-requirements.md) S7-01～06、[架构设计](../../../docs/specs/epic-CU/story-CU-S7/architecture-design.md)、[交互设计](../../../docs/specs/epic-CU/story-CU-S7/visual-interaction-design.md)、本 Change 的 Proposal/Design/Tasks/delta spec/[v3 样本](sample-definitions-v3.json)与 [AD-CU-10](../../../_bmad-output/planning-artifacts/architecture/architecture-Yonder-2026-09-09/AD-CU-10-AGENT-DESKTOP-TRUSTED-DELIVERY-SPIKE.md)。旧 AD-CU-07/08 仍为 Rejected。

| 验收 | 当前证据 | 当前裁决 |
|---|---|---|
| S7-01 来源 | [固定新上游基线](../../../docs/specs/epic-CU/story-CU-S7/evidence/source-gate-baseline-2026-11-17.md)核对 commit、Git tree、上游锁文件和样本哈希。 | 只读未修改来源可复核；新补丁、工具链、双平台制品尚不存在，完整 S7-01 未通过。 |
| S7-02/03 最终交付 | 已知调用点仍重新解析、自动等待；Windows TypeText 和 macOS headed TypeText 使用物理终端。[Windows 自建焦点切换诊断](../../../docs/specs/epic-CU/story-CU-S7/evidence/windows-focus-delivery-2026-11-17.md)证明前置目标焦点检查不能锁定 `SendInput` 最终元素。[WinForms .NET UIA 探针](../../../docs/specs/epic-CU/story-CU-S7/evidence/windows-retained-invoke-unavailable-2026-11-17.md)未取得 Invoke Pattern；[固定上游 Rust UIA 样本](../../../docs/specs/epic-CU/story-CU-S7/evidence/windows-retained-action-2026-11-17.md)则证明旧 NativeHandle 在同窗替换后拒绝动作，但旧 ref 仍重解析成功。 | 完整终端图、产品链路保留对象交付和双平台副作用证明缺失；物理交付机制尚未找到。 |
| S7-04 输入归属 | 已知发送入口无可信归属；既有 Windows 独立进程同标记样本。 | 新来源机制、真实用户和 macOS 原生证据缺失。 |
| S7-05 固定范围 | v3 样本继承 CU-S4 全部 15 项，期限和淘汰条件已写明。 | 尚未运行固定应用/取消/故障/分发等完整样本，不得缩减范围判通过。 |
| S7-06 派发关闭 | manifest 与只读门禁均为 `native_dispatch_admitted=false`。 | 当前保守关闭符合阶段要求，不等于 Driver 可用。 |

## 独立验证完成标准

验证者须核对固定来源、patch/source/lock/toolchain/制品哈希、逐动作最终交付图、Windows/macOS 同语义原生样本、受控 fixture 的零误投递和输入零误分/漏分，以及全部 15 样本和期限。失败或缺环境时明确签署 FAIL/`environment_unavailable`，不修改实现、不用合同层测试替代原生动作。只有两道机制门槛通过并修订 AD-CU-10，才能进入真实应用样本；再经独立验证通过方可 Archive。
