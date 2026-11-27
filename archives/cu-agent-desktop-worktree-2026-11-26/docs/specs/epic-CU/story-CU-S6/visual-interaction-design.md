# CU-S6 视觉与交互设计

## 入口与流程

本 Spike 没有新 UI。调用方为受控探针：读取 Windows 前台候选，复读稳定性并输出结构化结论；不启动 Worker，不改变前台，不触发系统授权窗口。用户在正式产品中仍看到 Windows CUA 为依赖缺失，BUA 与其他已接线能力维持现状。

## 状态与错误反馈

输出 `probe_ready`、`target_candidate`、`stable_read`、`admission_ready` 和封闭错误枚举；任何前置失败均输出 `admission_ready=false`。诊断失败不产生任务或桌面输入，也不展示“动作成功”。

## 无障碍与平台验证

本阶段无新视觉控件。Windows 证据是无敏感字段的原生结构化日志；macOS 须以等价窗口身份、输入归属、故障拒绝样本对照。缺平台环境标记 `environment_unavailable`，不能以 Windows 探针替代。

未来产品 Apply 的交互需在任务卡片显示目标/权限不可用、用户输入抢占、停止中、`unknown` 与 Observe 结果；只有实际停止确认后显示已暂停或交还。错误反馈不得包含窗口标题、输入内容或完整 SDK Payload。
