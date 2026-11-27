# CU-S6 架构设计

## 边界与依赖

保持现有 `GatewaySession`、Application 任务状态、Desktop 租约和 `CuaWorker` 不变。Spike 只在 `spikes/cua-windows-admission/` 进行读操作，不接 Agent Gateway，不写产品 SQLite，不注入输入。目标探针使用 Win32 前台窗口和进程实例，只输出布尔、计数及封闭错误枚举；不输出窗口标题、进程路径、输入正文或截图。

Windows 目标解析若无法持续证明“同一窗口对象”，或输入观察无法区分真实用户、其他注入与 Worker 当前 attempt，产品 Port 保持 `None`。低级钩子可做诊断，但须有独立存活证明；Raw Input 与可碰撞标记单独不足以准入。产品 Apply 需要另行接受 AD-CU-09，先更新产品 Story/OpenSpec，再修改 `TaskHost`、Adapter 和打包脚本。

现有 Accepted AD-CU-05 允许 SDK `scope=desktop` 透传，而 Worker 在此分支不注入窗口 PID/ID。CU-S6 只记录该路由与 Windows 可信前台目标门槛的关系，不在 Spike 中改变产品行为；准入前须通过架构决策确定安全语义或按动作类型拒绝，并据此更新产品 Story/OpenSpec。

当前[待审动作作用域方案](evidence/windows-action-scope-admission-proposal-2026-11-13.md)把 Windows 窗口动作、`scope=desktop` 动作及无窗口目标字段的 `launch_app` 分开核验。拟议 Windows 产品候选对后两类返回不支持；这不更改 macOS 基线，也不能替代窗口动作最终交付点身份绑定的原生证明。固定应用可由独立 fixture 准备，但应用启动能力仍须单列未验收，不能从产品需求中删去。

## 状态与契约

探针输出 `probe_ready`、`target_candidate`、`stable_read`、`admission_ready` 及封闭错误原因。`target_candidate` 仅表示单次基础条件成立；`admission_ready` 在本阶段固定 false。产品 Gateway 继续按 AD-CU-05 返回依赖缺失，正式任务状态不由探针持有。

## 失败与验证

Windows/macOS 都验证：唯一目标、同属性诱饵、窗口销毁重建、用户输入抢占、其他进程注入、Worker 输入、observer 丢失、取消/超时、动作后 Observe 和清理。Windows 加验 96/192 DPI、普通权限与高完整性拒绝、记事本及文件资源管理器；macOS 对照现有 AX/HID 路线。任一用户事件漏分、错误目标副作用或 observer 故障后继续派发，淘汰当前准入方案。无法取得 macOS 环境记 `environment_unavailable`，不得转 Accepted。
