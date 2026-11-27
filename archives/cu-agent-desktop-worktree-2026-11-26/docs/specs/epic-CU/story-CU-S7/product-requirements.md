# CU-S7 产品需求：可信交付与输入来源新机制 Spike

## 问题与目标

CU-S4/S5 证明固定候选的旧引用可能重绑定新元素，Windows 输入标记可由独立进程伪造，钩子卸载时线程仍可存活；两项核心门槛未通过且候选已 Rejected。用户 2026-11-17 授权建立新机制 Spike。目标是在有期限、统一样本和双平台证据约束下，判断新版固定 `agent-desktop` 能否作为**完整范围**的模型无关 CUA Driver，而不是继续重复合同层验证。

本 Story 只允许隔离候选来源与自建无敏感 fixture 的机制验证；不替换 trycua、不接产品 Gateway/Adapter、不改变任务协议或 SQLite、不执行真实用户任务。固定 15 样本保持最终验收范围。若机制门槛不能覆盖其中的物理键鼠动作，应明确淘汰候选。

## 范围与非目标

范围为固定新上游、独立补丁和双平台自建 fixture 的身份/输入机制验证。非目标包括跳过硬门槛直接运行 WPS/Office 等真实应用、修改产品 Adapter、扩大用户授权或把旧 CU-S4/S5 的已拒绝结果改为通过。

## 需求来源与分类

| 类别 | 来源章节或记录 | 本 Story 取用内容 |
|---|---|---|
| 原始需求 | [产品简报](../../../../_bmad-output/planning-artifacts/briefs/brief-Yonder-2026-09-09/brief.md)“面向 Agent 的本地执行”“CUA”“MVP 主干链路” | Windows/macOS 统一动作契约、用户授权、Observe、单前台 CUA 任务与跨应用执行。 |
| 原始需求 | [补充材料](../../../../_bmad-output/planning-artifacts/briefs/brief-Yonder-2026-09-09/addendum.md)“CUA 与 BUA 的 Task Space”“执行原则” | 用户接管、串行前台输入、故障保守处理。 |
| 后续用户变更 | 2026-11-17“这两个问题能解决么”“可以，做吧” | 允许对最终交付身份和可信输入来源开展**新的限时机制 Spike**，不表示问题已解决。 |
| 架构约束 | [AD-CU-07](../../../../_bmad-output/planning-artifacts/architecture/architecture-Yonder-2026-09-09/AD-CU-07-AGENT-DESKTOP-DRIVER-SPIKE.md)、[AD-CU-08](../../../../_bmad-output/planning-artifacts/architecture/architecture-Yonder-2026-09-09/AD-CU-08-AGENT-DESKTOP-V2-DELIVERY-PROOF.md) Rejected；[AD-CU-10](../../../../_bmad-output/planning-artifacts/architecture/architecture-Yonder-2026-09-09/AD-CU-10-AGENT-DESKTOP-TRUSTED-DELIVERY-SPIKE.md) Proposed | 旧候选不复活；固定完整样本、双平台、零误投递、零误分和原生派发关闭。 |
| 待审设计建议 | 保留并直用原生对象；Yonder 自有输入 Broker/OS 来源 | 仅为可证伪假设，不能当作已确认产品需求或可用能力。 |

## 验收条件

| ID | 可验证条件 | 来源映射 |
|---|---|---|
| S7-01 | Given 冻结上游 `8ffecc1d3d088727f8d84baf4dde0224aab2e8ad` 与 CU-S4 的 15 样本，When 准备新候选，Then 产生独立 source/patch/lock/sample/toolchain 哈希，旧 CU-S4/S5 来源与证据不变。 | 用户新 Spike；AD-CU-10 来源隔离 |
| S7-02 | Given 每个固定动作，When 审计 snapshot 至最终副作用路径，Then Windows/macOS 各有完整终端清单；任一重解析、重试、focus 或物理输入路径无法证明绑定冻结对象时，结果为 `unproven/rejected`，不派发。 | 产品简报 CUA；AD-CU-08 身份门槛 |
| S7-03 | Given 自建 fixture 同窗元素替换、整窗重建、完整 HWND 复用与 AX 替换，When 运行获准的受控机制样本，Then 旧对象零误投递；无法制造样本记 `environment_unavailable`，不记 PASS。 | CU-S4 `IDENTITY-01/02`；AD-CU-10 |
| S7-04 | Given 真实用户、其他进程同标记注入、当前 Worker 输入及观察器故障，When 两平台独立观察，Then 零误分/漏分，未知与丢失冻结；不能只依据事件标记、时间或钩子线程存活。 | 补充材料接管；CU-S4 `INPUT-01/02/03` |
| S7-05 | Given 固定样本范围含文本输入、点击、取消、故障、显示、权限、分发与 WPS/Office/文件管理器，When 任一必做动作缺可证最终交付机制或期限到期，Then 候选 Rejected；仅门槛双平台通过后才可修订 ADR、运行全部 15 样本和独立 Verification Goal。 | 产品简报 MVP；CU-S4 样本目录；AD-CU-10 |
| S7-06 | Given 门槛尚未双平台通过，When 产品或隔离 Worker 请求 agent-desktop 原生动作，Then 返回 `unsupported/not_delivered`；不修改 trycua 基线、Gateway 或任务状态。 | AD-CU-07/08/10；系统边界 |

## 验收映射

原始 CUA 契约映射 S7-02～05；用户新授权映射 S7-01～06；旧 Spike 的实测失败构成 S7-02～04 的对照样本；AD-CU-10 的期限、淘汰和隔离要求映射 S7-01、05、06。完成本 Story 的条件是按固定门槛得到可独立复核的技术结论；不能把 Windows 单平台机制检查记为产品能力完成。
