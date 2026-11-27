# Verification Goal：agent-desktop v2 隔离候选淘汰复核

状态：待非实施者独立复核；当前证据指向 FAIL。此文件是验证目标和证据映射，不是独立验证者已签署的 PASS，也不授权原生动作或产品接线。

## 对象与边界

- [CU-S5 产品需求](../../../docs/specs/epic-CU/story-CU-S5/product-requirements.md) V2-01～05、[架构设计](../../../docs/specs/epic-CU/story-CU-S5/architecture-design.md)、[交互设计](../../../docs/specs/epic-CU/story-CU-S5/visual-interaction-design.md)。
- [AD-CU-07](../../../_bmad-output/planning-artifacts/architecture/architecture-Yonder-2026-09-09/AD-CU-07-AGENT-DESKTOP-DRIVER-SPIKE.md) 与 [AD-CU-08](../../../_bmad-output/planning-artifacts/architecture/architecture-Yonder-2026-09-09/AD-CU-08-AGENT-DESKTOP-V2-DELIVERY-PROOF.md) 的截止和淘汰规则；本 Change 的 Proposal、Design、Tasks、delta spec 以及 `sample-definitions-v2.json` 继承的 15 个固定样本。
- 复核目标是确认 **Rejected 判定和派发关闭** 是否由证据支持。Rejected 不等于固定样本已全部执行，也不等于 Story Done 或 Archive。

## 当前证据判定

| 验收 | 可复核证据 | 当前判定 |
|---|---|---|
| V2-01 来源固定 | [2026-11-16 来源门禁复核](../../../docs/specs/epic-CU/story-CU-S5/evidence/v2-source-gate-recheck-2026-11-16.md)在 Linux 临时目录重现固定 revision、补丁和源码树哈希；原 D: 目录扫描等待磁盘 I/O 后终止，没有取得该目录的完整性结果。 | 临时来源可复现；原 Windows 工作目录不可用于候选构建。尚无 v2 机制补丁或双平台制品。 |
| V2-02 最终交付身份 | 同一只读源码门禁仍发现 action 重新解析保存引用、自动等待重试及 landing handle 丢弃；[Windows 原生复核](../../../docs/specs/epic-CU/story-CU-S5/evidence/windows-native-gates-recheck-2026-11-16.md)复现同窗替换后旧引用可重绑定，512 次重建没有命中完整 HWND 复用；[AD-CU-08](../../../_bmad-output/planning-artifacts/architecture/architecture-Yonder-2026-09-09/AD-CU-08-AGENT-DESKTOP-V2-DELIVERY-PROOF.md) 要求 Windows/macOS 最终副作用交付点证明。 | 未通过；同窗替换、整窗重建及完整 HWND 复用/AX 替换的双平台交付证明不存在。 |
| V2-03 输入归属与抢占 | [Windows 原生复核](../../../docs/specs/epic-CU/story-CU-S5/evidence/windows-native-gates-recheck-2026-11-16.md)复现独立进程同 `dwExtraInfo` 标记与钩子卸载后线程存活漏报；[双通道对照](../../../docs/specs/epic-CU/story-CU-S5/evidence/windows-f24-correlation-recheck-2026-11-16.md)在受控 F24 样本中观察到卸载前 1/1、卸载后 0/1，但未证明持续健康；[来源门禁复核](../../../docs/specs/epic-CU/story-CU-S5/evidence/v2-source-gate-recheck-2026-11-16.md)仍报告 Windows 三个发送入口未绑定可信 attempt、macOS 两处候选入口无 attempt 标记。 | 未通过；真实用户/其他注入/当前 Worker 的零漏分归属和观察器失效冻结未证明。 |
| V2-04 派发关闭 | [固定源码门禁](../../../docs/specs/epic-CU/story-CU-S5/evidence/v2-source-gate-recheck-2026-11-16.md)报告 `native_dispatch_admitted=false`；产品仍使用 AD-CU-05 trycua 基线，未接此候选。 | 关闭条件符合预期；不能把保守拒绝记为 Driver 可用。 |
| V2-05 固定样本与独立验证 | 原 2026-11-11 截止日前 V2-02/03 未通过，没有同一 v2 补丁集的 Windows/macOS 原生固定应用、动作、故障和分发样本。 | 未执行；环境及前置门禁缺失，不得用缩小样本或延长期限判通过。 |

## 独立复核完成标准

验证者须核对原始命令输出、冻结 manifest、样本目录与 ADR，确认上述失败/缺失类别准确；不得修改实现或以只读结果替代动作交付。若证据仍如上，应签署 FAIL，并确认 AD-CU-07/08 的 Rejected、CU-S5 `deferred`、原生 `unsupported/not_delivered` 和产品 trycua 基线保持一致。复核尚未签署，因此本 Goal 不能记为 PASS 或 Archive。
