# 云端会议音频拆分技术路线增量规格

## Requirements

### Requirement: 授权与来源隔离

技术候选只有在明确授权的会话内接收来源分明的公开测试音频；未授权样本必须零上传。系统混音不得被自动归为会议对方。

#### Scenario: 未授权运行

Given 未建立有效会话，When 测试客户端运行，Then 不发送音频帧，结构化结果为 `uploaded_frames=0`。

#### Scenario: 双路交错

Given 两个不同的公开 WAV，When 按两路序列交错发送，Then 结果来源与逐路单路基线一致，乱序或重复有可观察错误或幂等处理。

### Requirement: 控制优先与有界失联

媒体传输不得无限阻塞停止/取消；缓冲有上限，丢弃须显式标记不完整，不得把未知回执自动当成功。

#### Scenario: 云端断连

Given 正在发送公开音频，When 连接断开且缓冲达到上限，Then 停止继续排队，记录缺口和错误码，仍能本地停止。

### Requirement: 模型路线真实对照

MeetMind 文件 ASR Worker 只能作为离线基线，流式候选必须证明两个来源的部分与最终片段；不能以源码接口存在或模型包可下载替代运行证据。

#### Scenario: 缺少双平台证据

Given 只有 Windows 实测，When 汇总路线结论，Then macOS 为 `environment_unavailable`，AD-VI-04 保持 Proposed，不创建产品实施 Change。
