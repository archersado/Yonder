# Region Question Submit Delta

## ADDED Requirements

### Requirement: Windows 圈选附件产品闭环

系统 MUST 在已支持的Windows 96/192 DPI范围内，使确认卡显示的本轮圈选PNG通过同一已认证AgentSession作为临时附件交付，并在Agent完成PNG解码后得到稳定输入结果。独立捕获探针、仅确认卡显示或其他平台证据不得替代本闭环。

#### Scenario: Windows Agent接受本轮截图

- **GIVEN** 用户从正式桌宠或托盘入口在受支持的Windows单显示器完成圈选
- **AND** 当前已认证AgentSession声明`user_input_attachment`
- **WHEN** 确认卡显示本轮PNG且用户发送非空问题
- **THEN** 同一会话按begin、chunk、finish、`agent.input`顺序交付该PNG
- **AND** Agent成功解码PNG、确认`agent.input`引用该附件并返回accepted
- **AND** Yonder显示成功并清除本轮Preview与附件状态

#### Scenario: Agent不支持Windows截图附件

- **GIVEN** 确认卡已经显示本轮PNG
- **WHEN** 当前已认证AgentSession没有声明`user_input_attachment`
- **THEN** 系统显示当前Agent不支持截图提问，不发送文字或附件，不切换Agent

#### Scenario: Windows附件被拒绝或结果未知

- **GIVEN** 系统已经开始发送本轮PNG
- **WHEN** Agent拒绝附件或输入，或者Named Pipe断连、超时或返回unknown
- **THEN** 系统不得自动重试、不得切换Agent、不得把纯文字发送伪装成成功
- **AND** 系统清理本机附件缓冲并显示“截图未发送”或“是否送达未知”；再次发送图片必须重新圈选

#### Scenario: 旧Preview generation不得覆盖当前图片

- **GIVEN** 用户已经重新圈选、取消或开始新的Preview generation
- **WHEN** 旧捕获或旧附件结果随后返回
- **THEN** 系统拒绝旧结果并释放其图片字节，不得覆盖当前确认卡或关联到当前`agent.input`

### Requirement: Windows附件闭环证据边界

系统 MUST 以无敏感内容的结构化记录证明Windows产品闭环，不得为验证而扩大数据暴露。

#### Scenario: 记录闭环结果

- **WHEN** 实现者或独立验证者运行Windows附件闭环矩阵
- **THEN** 证据只记录能力、阶段、DPI、逻辑/物理尺寸、MIME、字节数、分块数、PNG解码结果、输入结果和清理状态
- **AND** 证据、日志、SQLite、任务事件与Outbox不得包含问题正文、截图像素、base64、完整哈希、本机路径或完整Agent Payload
