# Design：新机制证伪顺序

## 来源与隔离

新候选独立于 CU-S4/S5；固定上游 commit `8ffecc1d3d088727f8d84baf4dde0224aab2e8ad`，版本化 manifest 引用源码、补丁、锁文件、样本和工具链哈希。隔离 Supervisor 经 inherited stdio JSONL 调用受监管 Worker。产品代码不引用新候选。

## 阶段 0：只读终端图

从 snapshot 原生对象、引用持久化、动作重新解析、自动等待、focus/坐标 fallback、Windows UIA/SendInput 与 macOS AX/CGEvent 的终端逐一追踪。每个固定动作输出终端类型、能否保留同一对象、交付点证据和缺口；不得从源码字符串匹配推导最终交付安全。物理动作若没有可测试的最终目标约束，记录 `delivery_unproven` 并停止扩大范围。

## 阶段 1：自建 fixture 机制

仅 AD-CU-10 允许的无敏感 fixture 可运行受控动作。保留 UIA/AX 原生对象并在同窗元素替换、整窗重建和窗口 ID 复用/AX 替换时验证零误投递。Windows 真实用户/独立进程同标记/当前 Worker 与故障通道分别计数；macOS 同语义。`dwExtraInfo`、`eventSourceUserData`、钩子线程存活或时间相关均不能认证当前 Worker。未知与观察器丢失先冻结。任一误投递或误分立即 Rejected。

## 阶段 2：决策和完整样本

阶段 0/1 在同一补丁集双平台通过后先修订 AD-CU-10，才执行 CU-S4 继承的全部 15 个真实应用、取消、故障、权限、显示与分发样本；独立 Verification Goal 复核后判定路线。期限到仍缺关键证明时 Rejected。原生产品派发与 Gateway 接线始终属于后继 Story。

## 反馈与证据

封闭裁决 `source_mismatch | delivery_unproven | input_unattributed | observer_lost | environment_unavailable | rejected | gate_passed`；证据只记布尔、计数、耗时、哈希和样本版本。未知副作用 `unknown`、零自动重试；未过门禁 `unsupported/not_delivered`。不记录输入、内容、截图或完整窗口树。
