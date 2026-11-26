# VI-S2 云端拆分 Spike 任务

- [x] 核对 MeetMind Windows 默认混音、独立双轨文件路径、文件 ASR Worker 与 Edge Fabric 分块存储边界
- [x] 记录 ASR 交付 ZIP 实测体积及 Yonder WSS Connector 尚未实现的事实
- [x] 建立 Proposed AD-VI-04、Story 候选设计、Spike Proposal/Design/Delta Spec 和独立 Verification Goal
- [x] WSL/Linux 本机 TLS WebSocket 公开双路 WAV 传输机制样本：逐路哈希、未授权拒绝、有界队列和停止优先；仅部分覆盖 CL-01/02/04
- [x] WSL/Linux 公开 WAV 模拟媒体时间戳：逐路递增，倒退帧拒绝且不计入已收帧；原生时钟仍未验证，CL-02 仅部分覆盖
- [x] WSL/Linux 本机 WSS 接入固定 sherpa-onnx 2.0.1 两在线流：公开音频两路增量更新、输入关闭后结果与等分块单路基线一致；仅部分覆盖 CL-02/03
- [x] WSL/Linux 故障复核：每连接状态隔离、重复/乱序拒绝、8 帧满队列拒绝、首帧在途时停止优先；重连暴露缺少恢复协议，CL-05 未通过
- [x] WSL/Linux 公开音频恢复机制样本：回执丢失后查询已接收序列、重复帧幂等；服务端会话丢失显式 `lost`，不盲目补传。CL-05 仅部分覆盖
- [x] WSL/Linux 两进程重启样本：序列元数据重启后可读，旧会话显式 `lost`，新片段可启动；未恢复 ASR 流，CL-05 仅部分覆盖
- [x] WSL/Linux 单次资源测量：记录公开双路 ASR 测试进程 RSS/CPU、模型文件字节与首增量时间；仅部分覆盖 CL-08
- [x] Windows 原生进程公开双路 ASR 单次资源测量：约 10 ms 轮询工作集并记录 CPU/墙钟；仅部分覆盖 CL-08
- [ ] 冻结公开双路样本及 MeetMind Worker/本地小模型/云端流式候选制品哈希
- [ ] 用公开双路样本执行质量、时延、端包/内存/网络和成本对照
- [ ] 单连接媒体逻辑流在真实云网络与产品 Gateway 外的完整压测：控制优先级、背压、序列、断线、停止；本机机制样本不足以关闭此项
- [ ] 云端身份/租户隔离、默认无原音留存、日志脱敏和删除机制证据
- [ ] Windows/macOS 原生双路与真实会议应用证据，复用 AD-VI-03 统一样本；Mac 当前 `environment_unavailable`
- [ ] 独立 Verification Goal 复核与 AD-VI-04 接受/淘汰结论；未通过不做产品接线
