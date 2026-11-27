# CU-S5 视觉与交互设计

## 入口与流程

隔离 Supervisor 是唯一调用入口：先核对固定来源，再运行目标和输入的只读门禁探针，双平台独立复核通过前不进入原生动作阶段。本 Story 不提供产品 UI。

## 状态与错误反馈

本 Story 无产品 UI。调用方是隔离 Spike Supervisor；可观察状态为 `source_verified`、`identity_unproven`、`input_observer_unready`、`environment_unavailable`、`gate_passed`、`rejected`。每次探针返回状态和无敏感信息的证据文件路径；拒绝原因用封闭错误码，不输出目标窗口内容或输入正文。

当目标对象连续性或输入来源不可证时，Supervisor 不显示“准备就绪”，Worker 对动作返回 `unsupported/not_delivered`；用户接管仍按现有 Application 语义冻结新派发。在途副作用不明时显示 `unknown` 且不自动重试。缺 macOS 原生环境时明确显示 `environment_unavailable`，不以 Windows 结果替代。

## 无障碍与平台验证

隔离 fixture 的目标须可由 Windows UIA/macOS AX 唯一识别，验证结果以两平台原生结构化日志给出；不能把单平台证据当成双平台通过。原生动作门禁未过时不采集真实应用画面。

没有截图或视觉稿需求；Windows/macOS 原生证据仅在门禁允许的 fixture 阶段采集结构化日志，后续如修改 UI 再单独设计交互。
