# Verification Goal：Windows trycua 产品准入 Spike

状态：待独立复核；截至 2026-11-16 上午，现有证据不足以通过。本文件提供复核对象与判定，不声称实施者的自检等于独立验证。

## 复核范围

- Story：[CU-S6 产品需求](../../../docs/specs/epic-CU/story-CU-S6/product-requirements.md) 的 WIN-CUA-01～03；[架构设计](../../../docs/specs/epic-CU/story-CU-S6/architecture-design.md)与[交互设计](../../../docs/specs/epic-CU/story-CU-S6/visual-interaction-design.md)。
- 决策：[AD-CU-09](../../../_bmad-output/planning-artifacts/architecture/architecture-Yonder-2026-09-09/AD-CU-09-WINDOWS-TRYCUA-ADMISSION.md) 条件 1～4 与截止规则；[AD-CU-05](../../../_bmad-output/planning-artifacts/architecture/architecture-Yonder-2026-09-09/AD-CU-05-AGENT-COMPUTER-GATEWAY.md) 的现行产品边界。
- OpenSpec：本 Change 的 proposal、design、tasks 与 `windows-cua-admission` delta spec。Windows `ComputerUsePort` 在准入前应保持未装配。
- 环境：2026-11-16 在 Windows x64 普通权限环境通过 WSL 调用 PowerShell 原生探针；当前会话没有 macOS 原生运行环境。上述环境仅覆盖只读/诊断样本，不覆盖产品任务执行。

## 验收映射与当前证据

| 条件 | 当前证据 | 判定 |
|---|---|---|
| WIN-CUA-01 / AD-CU-09 条件 1 | [前台与 SDK 对照](../../../docs/specs/epic-CU/story-CU-S6/evidence/windows-foreground-recheck-2026-11-16.json)为稳定只读候选；[受控窗口重建](../../../docs/specs/epic-CU/story-CU-S6/evidence/windows-lifecycle-recheck-2026-11-16.json)拒绝旧 HWND，但未出现完整复用；[原生交付边界审计](../../../docs/specs/epic-CU/story-CU-S6/evidence/windows-sdk-native-delivery-boundary-audit-2026-11-13.md)无法证明动作交付点仍绑定同一窗口对象。 | 未通过：窗口代际与最终投递身份缺证据。 |
| WIN-CUA-02 / 条件 2 | [F24 双通道对照](../../../docs/specs/epic-CU/story-CU-S6/evidence/windows-f24-event-correlation-control-2026-11-13.json)与[钩子卸载对照](../../../docs/specs/epic-CU/story-CU-S6/evidence/windows-f24-event-correlation-detached-2026-11-13.json)仅覆盖受控单事件；没有真实用户/Worker/其他注入的可靠归属和持续钩子健康证明。 | 未通过：未知来源不能解锁派发。 |
| WIN-CUA-03 / 条件 3 | Windows 产品 [Gateway 只读握手](../../../docs/specs/epic-CU/story-CU-S6/evidence/windows-product-gateway-read-only-2026-11-13.json)仍为 `dependency_missing`；没有 Windows/macOS 同语义产品任务、取消、抢占、逐步 Observe 的原生闭环。 | 未通过：双平台产品样本缺失。 |
| WIN-CUA-03 / 条件 4 | [Windows 来源复核](../../../docs/specs/epic-CU/story-CU-S6/evidence/windows-package-recheck-2026-11-16.json)确认现有版本与签名状态；[五包 tarball 核对](../../../docs/specs/epic-CU/story-CU-S6/evidence/windows-npm-tarball-verification-2026-11-14.json)通过；Yonder 自身正式 Windows 包、签名身份及安装/卸载清理未验证。 | 未通过：分发责任链未闭合。 |

## 独立验证者执行项

1. 复核上述原始 JSON、脚本与锁文件，确认判定只覆盖实际运行范围，并检查 Windows 产品 `ComputerUsePort` 与 Gateway 能力仍关闭。
2. 对 AD-CU-09 固定语义补齐或明确记录缺失的 Windows/macOS 原生样本；不得用只读候选、静态 SDK schema、聚合输入计数或 fixture 预启动代替动作交付、输入抢占和 `launch_app` 验证。
3. 任一硬门槛缺失则给出 FAIL/`environment_unavailable`，不得将 AD-CU-09 转 Accepted、接入产品 Port、Archive 或将 Story 标 Done。若在 2026-11-16 截止时仍不满足，按 ADR 的截止规则收口为 Rejected，或建立明确不同的新候选决策；不可默许延长期限。

当前结论：**未达到通过条件；独立验证尚未签署结果。**
