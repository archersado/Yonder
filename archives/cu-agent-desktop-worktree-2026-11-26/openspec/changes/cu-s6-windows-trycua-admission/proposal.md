# Proposal：Windows trycua 产品准入 Spike

关联 CU-S6 与 Proposed AD-CU-09。现有 trycua 0.25.0 在 Windows 独立探针中可操作普通权限应用，但 `TaskHost` 尚无可信目标和输入抢占责任链。先验证这两项机制，再决定是否单独创建产品 Apply；本 Change 不修改 Gateway、任务协议或产品组合根。

截止日 2026-11-16。固定 Windows/macOS 同语义样本；任何错误目标副作用、用户输入漏分或 observer 故障后继续派发均淘汰当前方案。缺平台环境不得判通过。

## Architecture Impact

`architecture-change`，限于 Windows CUA 准入责任链的隔离 Spike。产品依赖、协议、持久化、Gateway 和组合根均不变；产品 Apply 必须在 AD-CU-09 Accepted 后另建 Change。
