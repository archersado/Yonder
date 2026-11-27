# Design：Windows CUA 准入

阶段 0 的只读探针核对当前输入桌面的前台窗口、进程实例、可见性和重复读取稳定性，输出无敏感字段的结构化结果，`admission_ready` 恒为 false。阶段 1 才验证独立输入观察、Worker 归属、窗口代际及故障冻结；样本经双平台独立复核后更新 AD-CU-09。阶段 2 在新产品 Story 中修改 `TaskHost`、Adapter 和分发，不由此 Spike 直接开放能力。

现行 `computer.step`、Desktop 租约、逐步 Observe、`unknown` 和 Agent 完成权不变。Agent 不提交 PID/HWND/原生对象。输入来源不能证明时冻结；不以低级钩子、Raw Input 或可伪造标记单独准入。

准入设计评估需区分可注入窗口目标的动作、`scope=desktop` 动作和 `launch_app` 等无目标字段的动作。当前待审建议是 Windows 候选拒绝后两类，同时保持 macOS 已接受行为；固定记事本/文件资源管理器由独立 fixture 准备，不能把预启动算作 Windows 应用启动能力。正式产品例外须先经架构决策和后续 Apply Story/OpenSpec，CU-S6 不改现有产品执行路径。
