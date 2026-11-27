# Proposal：agent-desktop 可信交付与输入来源新机制 Spike

状态：Proposed。期限：2026-11-17 至 2026-11-23。关联 [CU-S7](../../../docs/specs/epic-CU/story-CU-S7/README.md)、[AD-CU-10](../../../_bmad-output/planning-artifacts/architecture/architecture-Yonder-2026-09-09/AD-CU-10-AGENT-DESKTOP-TRUSTED-DELIVERY-SPIKE.md)。

## Why

AD-CU-07/08 已淘汰原候选；用户要求验证两个尚未解决的硬门槛。固定上游的新 revision 仍有目标重解析与无可信输入归属路径。需要一个真正可证伪的新机制 Spike，先判断物理动作最终目标是否可约束，以及 Host 是否能可靠识别当前 Worker 与外来输入；否则及时淘汰，不重复外围合同测试。

## What Changes

- 固定 `8ffecc1d3d088727f8d84baf4dde0224aab2e8ad`，建立独立来源、补丁、锁文件、工具链与样本哈希；旧 CU-S4/S5 目录不变。
- 对全部动作终端绘制最终交付调用链，并以自建 fixture 验证保留对象、替换、重建与输入来源假设。
- 继承 CU-S4 的 15 个必做样本；门槛不通过或期限到即输出 Rejected。门槛通过后先修订 ADR，再进入固定真实应用样本和独立 Verification Goal。
- 产品 trycua 基线、Adapter、Gateway、任务协议、SQLite 与 UI 均不变。

## Architecture Impact

`architecture-change`，仅隔离 CU Spike 的候选交付与观察机制。Application 仍是任务与准入状态所有者；不增加本地服务、第二状态源或长期双执行栈。无协议/数据迁移。
