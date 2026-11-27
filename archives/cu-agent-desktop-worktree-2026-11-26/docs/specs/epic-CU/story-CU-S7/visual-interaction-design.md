# CU-S7 视觉与交互设计

## 入口与流程

本 Story 无产品 UI。调用方是隔离 Spike 操作者与 Supervisor：读取固定来源 manifest → 执行只读终端/来源清单 → 在门禁允许时运行自建 fixture → 读取结构化裁决。用户没有新任务入口，也不会看到 agent-desktop 控制提示；真实应用动作、产品 Gateway 和 trycua 基线不变。

## 状态与错误反馈

每次运行返回样本 ID、平台、固定 revision、阶段、来源哈希、封闭裁决、拒绝原因和证据路径。`source_mismatch`、`delivery_unproven`、`input_unattributed`、`observer_lost`、`environment_unavailable` 均明确显示“未获准派发”；不得把未观察到错误显示为“已就绪”。窗口内容、按键、坐标、标题、完整窗口树、截图和输入正文不进入诊断输出。`unknown` 不显示为成功或可自动重试。

## 无障碍与平台验证

Windows 自建 UIA fixture 与 macOS 自建 AX fixture 均以固定非敏感角色/代际/计数验证目标及诱饵；文本输入样本使用固定无敏感标记。真实用户输入抢占样本须由独立原生 Oracle 计数，不重新录制 Agent 输入。键盘或权限不可用时返回封闭错误。证据分别来自 Windows/macOS 原生结构化日志；缺 macOS 环境不能由 Windows 截图或日志代替。由于没有产品 UI，本 Story 不产出视觉稿；若后来新增 UI，须另行设计并提交双平台截图/视频。
