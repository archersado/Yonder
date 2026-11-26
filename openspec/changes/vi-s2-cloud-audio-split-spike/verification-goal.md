# VI-S2 云端拆分 Spike 独立 Verification Goal

状态：未通过（2026-11-26 到期复核）。关联 [Story](../../../docs/specs/epic-VI/story-VI-S2/README.md)、[AD-VI-04](../../../_bmad-output/planning-artifacts/architecture/architecture-Yonder-2026-09-09/AD-VI-04-CLOUD-MEETING-AUDIO-SPLIT.md)、[统一样本](sample-catalog.md)和本 Change。

独立验证者复核 CL-01～08、AD-VI-03 的 ML-01～10、制品与公开样本哈希、真实运行的资源/延迟数据、双平台原生与会议应用证据、隐私和租户隔离。检查音频/正文未进任务事件、Outbox 或日志，用户真实音频未在 Spike 中上传。失败退回 Spike；缺 Mac 环境记 `environment_unavailable`，不把 Windows 子范围标整体 PASS。通过并形成 Accepted AD 后才允许产品实施 Change 和 Archive。

当前完成静态源码核对、方案与本机传输机制样本；没有真实云端服务、完整传输压测或双平台结果，Goal 未通过。

[WSL/Linux 本机 WSS 公开音频样本](../../../docs/specs/epic-VI/story-VI-S2/evidence/wsl-public-wss-media-2026-11-18.md)只部分覆盖 CL-01/02/04；真实云网络、产品 Connector、Windows/macOS 原生与故障矩阵仍未通过。Goal 状态不变。

[模拟媒体时间戳样本](../../../docs/specs/epic-VI/story-VI-S2/evidence/wsl-public-wss-timestamp-2026-11-23.md)验证逐路倒退拒绝，但时间戳来自公开 WAV 采样点；原生单调时钟、跨设备同步与真实云端仍未验证。CL-02 仅部分覆盖。

[WSL/Linux 本机 WSS 双路流式 ASR 对照](../../../docs/specs/epic-VI/story-VI-S2/evidence/wsl-public-wss-dual-asr-2026-11-18.md)只部分覆盖 CL-02/03；增量结果和输入关闭后的服务端 `final` 均可用，但尚未证明模型端点检测与实时会议最终片段。Goal 状态不变。

[2026-11-23 故障复核](../../../docs/specs/epic-VI/story-VI-S2/evidence/wsl-public-wss-fault-recheck-2026-11-23.md)增强 CL-02/04 的本机机制证据；当时的样本暴露 CL-05 无确认序列查询，后续由独立恢复样本部分补足。CL-06 生产身份/租户隔离与 CL-07 云端清理仍无证据，Goal 未通过。

[回执丢失与会话丢失样本](../../../docs/specs/epic-VI/story-VI-S2/evidence/wsl-public-wss-resume-2026-11-23.md)补足单进程内的确认序列查询和重复幂等机制；服务重启后的持久恢复、模型流重建与真实公网仍未验证。CL-05 仅部分覆盖，Goal 未通过。

[真实测试进程重启样本](../../../docs/specs/epic-VI/story-VI-S2/evidence/wsl-public-wss-process-restart-2026-11-23.md)验证临时 SQLite 序列元数据跨进程可读、旧会话显式 `lost` 和新片段启动；未证明 ASR 流恢复、确认与推理原子性或真实云持久化。CL-05 仍仅部分覆盖，Goal 未通过。

[本机资源单次样本](../../../docs/specs/epic-VI/story-VI-S2/evidence/wsl-public-asr-resource-2026-11-23.md)只为 CL-08 提供 WSL/Linux 测试进程与模型文件量级，未测真实云并发成本或候选质量对照；不能作为云端容量验收。

[Windows 公开双路 ASR 资源样本](../../../docs/specs/epic-VI/story-VI-S2/evidence/windows-public-asr-resource-2026-11-23.md)补充本地小模型进程的采样工作集、CPU 与墙钟时间；没有原生采集接线或云端并发。CL-08 仍仅部分覆盖，Goal 未通过。

2026-11-26 到期结论：CL-01～08 未取得完整双平台、真实云网络、产品 Connector 和隐私/租户隔离证据，独立 Goal 不通过。本轮 AD-VI-04 判为 Rejected；不得 Archive 为 Done 或开启 VI-S2 产品接线。
