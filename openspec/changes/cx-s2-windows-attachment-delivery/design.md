# Design：Windows 圈选附件交付闭环

## 产品链与所有权

正式Desktop从桌宠或托盘可信命令创建唯一PreviewSession。Windows Adapter按AD-CX-01只在同轴96/192 DPI、单显示器和既有限额内返回PNG；Application持有本轮generation和附件生命周期。确认卡只显示与当前generation绑定的内存PNG。

`AgentInputHub`在提交时冻结当前支持附件的已认证Agent会话，生成稳定input/attachment标识。`local_agent_socket`继续在同一Named Pipe会话按attachment begin、chunk、finish、`agent.input`顺序交付。受控Agent只从会话帧重组附件，校验MIME、总量、顺序和PNG解码，再返回稳定结果；不得读取Yonder本机路径。

## 失败复现与诊断

实施必须先在当前代码上复现用户路径并输出无敏感内容的结构化阶段记录：`capture`、`preview-generation`、`session-capability`、`attachment-transfer`、`agent-input`、`cleanup`。每阶段只记录布尔值、DPI、逻辑/物理尺寸、MIME、总字节数、分块数、结果分类和清理状态。

若失败发生在捕获或generation绑定，只修改Desktop/Windows捕获与PreviewSession交界；若发生在能力协商或传输，只修改既有Agent input/local socket链；若受控Agent已解码而外部工具未展示图片，记录为调用方呈现边界，不在Yonder内增加通用渲染器。任何修复都不得新增协议模型、第二状态所有者或持久化字段。

## 结果与清理

accepted必须同时满足：确认卡显示本轮PNG、Agent在同一会话完成PNG解码、`agent.input`引用该附件、Yonder收到accepted并清除Preview与附件状态。unsupported不发送任何文字或附件；rejected清理并要求重新圈选；unknown/断连清理本机缓冲、明确结果未知且不自动重试。重新圈选后旧generation的捕获或传输结果不得覆盖当前确认卡。

## 验证

实现者提供Windows 96 DPI和192 DPI accepted闭环，以及unsupported、rejected、unknown/断连、重新圈选旧代次隔离的结构化证据。非实现者从干净构建独立复跑同一矩阵，核对协议帧上限、附件上限、PNG解码、结果反馈、数据目录/SQLite/Outbox/日志差分和无残留；PASS后才能Archive。
