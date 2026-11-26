# VI-S2 架构设计

## 边界与依赖

复用VI-S1的Application语音会话与ASR Port，新增Windows/macOS系统音频来源Adapter；双路音频在Application按来源合并为转写时间线。Adapter不写文件、不调Agent、不识别会议语义。

导出经FI/Document Port，纪要请求经未来可信Gateway用户请求契约；任务由Agent创建。Desktop只展示会话快照，不持有转写事实。

## 状态与契约

会话状态候选为`idle → starting → listening → stopping → review|failed`，每个音源独立拥有`starting|active|muted|silent|failed|stopped`。原始 PCM 只在有界队列内短暂存在。按 Proposed AD-VI-03，候选默认仅内存保留本轮转写；用户明确保存后才导出，持久化格式、原子写入和删除策略在产品实施 ADR 中定案。试验阶段不写音频或正文。

## 双平台技术路线门禁

统一 Spike 按 AD-VI-03 覆盖 macOS Process Tap 候选、Windows WASAPI loopback 候选、麦克风并用、蓝牙通话模式、设备切换、权限撤销、双路时钟对齐、背压和进程退出。ASR 服务与凭据接线单独决策，不使用参考仓库内密钥。Windows loopback 是系统输出混音，必须在 UI/事件上如实标成“系统声音”，不推断为“会议对方”。

两平台必须产出相同的来源、时间和错误分类；平台差异由Adapter吸收。若系统版本不支持系统音频，能力明确降级为仅麦克风，不能用屏幕录制或虚拟声卡偷偷替代。

## 失败与验证

开始前明确列出将采集的音源；系统安全界面与用户排除应用不采集。任一路失败不得拖死另一条，但完整性缺口必须进入会话结果。未知外部提交不自动重试。

## 架构影响

会议音频是产品简报之外的新采集类别，Proposed AD-VI-03 先限定技术 Spike；产品实施前须更新 Architecture Spine 与权限能力表并接受 ADR。VI-S1、FI-S1 和 Agent 用户请求协议是前置门禁。

## 云端识别拆分候选（待审设计建议）

用户已选定原生双路采集加独立云端流式 ASR。Proposed [AD-VI-04](../../../../_bmad-output/planning-artifacts/architecture/architecture-Yonder-2026-09-09/AD-VI-04-CLOUD-MEETING-AUDIO-SPLIT.md) 仅允许隔离 Spike：Application 继续拥有会话/授权/时间线，原生 Adapter 分路采集，独立云端服务承载模型与推理；MeetMind 文件 Worker 仅作离线质量基线。当前没有可复用的云端 WSS Connector 实现，媒体协议不能伪装为 `agent.input` 或任务事件。产品接线前须验证传输、隐私和双平台样本，并修订 ADR 至 Accepted。
