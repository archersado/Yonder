# Proposal：CX-S2 Windows 圈选附件交付闭环

关联Story：CX-S2；关联决策：Accepted AD-CX-01、AD-CX-02、AD-VI-02。

## 问题

Windows 96/192 DPI区域捕获、确认卡和通用Agent附件协议已有分段证据，但真实用户仍反馈圈选后图片未显示。当前没有一份绑定同一正式产品运行的证据，能够证明真实圈选生成的本轮PNG既显示在确认卡，又由同一已认证`AgentSession`接收并解码，最后随`agent.input`得到稳定结果。因此不能判断失败位于捕获、Preview generation、能力协商、附件传输、Agent输入还是结束清理。

## 变更

新增Windows正式产品闭环验证夹具和有界阶段诊断：从桌宠/托盘真实入口开始，受控本地Agent显式声明`user_input_attachment`，接收begin/chunk/finish/input，解码PNG并返回accepted、rejected或unknown。先提交可重复失败复现，再只在现有责任模块内修复根因，并覆盖96 DPI与192 DPI、能力缺失、拒绝、unknown/断连及旧Preview generation隔离。

Architecture Impact：conforming。复用现有PreviewSession、Windows WGC模块、`AgentInputHub`、Rust协议和Named Pipe `AgentSession`；不新增协议字段、持久化、连接、状态所有者、默认权限或依赖方向。

## 非目标

- 不扩大到120/144/168 DPI、异轴DPI、跨显示器或云端WSS。
- 不实现通用文件附件或Agent侧通用图片渲染器。
- 不把独立WGC像素探针、确认卡截图或macOS附件证据当作Windows产品闭环。
- 不在证据、日志、任务事件、Outbox或SQLite中保存问题正文、截图、base64、完整哈希、本机路径或完整Agent Payload。
