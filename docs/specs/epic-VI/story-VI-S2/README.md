# VI-S2 会议伴听与实时转写

Story: VI-S2  
Epic: VI  
Status: design-review
OpenSpec: vi-s2-meeting-audio-route-spike

## 设计文档

- [产品需求](product-requirements.md)
- [架构设计](architecture-design.md)
- [视觉交互设计](visual-interaction-design.md)

## 当前状态与前置条件

2026-11-17 已复核三份设计与需求来源，关联当时提出的 [AD-VI-03](../../../../_bmad-output/planning-artifacts/architecture/architecture-Yonder-2026-09-09/AD-VI-03-MEETING-AUDIO-ROUTE.md)。依赖 VI-S1 的音频会话、权限和 ASR 路线；Windows 产品语音入口仍不可用。系统音频、双路 ASR、保留策略和双平台统一样本尚未通过。本轮只执行了限时技术 Spike，不生成产品实施 Proposal，不标 ready。

2026-09-23 设计增量：三份设计已具备审阅条件；仍以 VI-S1 双平台门禁为实施前置，不生成 Proposal。

## OpenSpec 与验证

技术 Spike 已建 [OpenSpec](../../../../openspec/changes/vi-s2-meeting-audio-route-spike/proposal.md)及 [独立验证目标](../../../../openspec/changes/vi-s2-meeting-audio-route-spike/verification-goal.md)。用户确认本机只做 Windows 测试，macOS 原生样本记录 `environment_unavailable`，不能关闭完整 Story。参考插件的会议感知、声纹和云密钥均不直接迁移。

[Windows 零采集端点预检](evidence/windows-endpoint-preflight-2026-11-17.md)确认本机默认输出和麦克风端点可取得 WASAPI 格式；无参数双路探针零采集。此结果只关闭能力预检，不满足双路采集、ASR 或产品就绪。

用户明确授权后，[Windows 5 秒双路原生样本](evidence/windows-dual-capture-2026-11-17.md)取得系统声音流 239520 帧、麦克风流 239040 帧，两路 `Stop` 均成功。该样本仅关闭当前设备的显式启动/停止机制，不证明来源隔离、转写或完整听记；Story 仍为 design-review。

[Windows 公开中文 ASR 对照](evidence/windows-public-asr-smoke-2026-11-17.md)使用固定 `sherpa-onnx` 运行库与模型，对两个模型自带 WAV 产生非空中文结果；输出 `is_final=false`，尚未证明双路实时转写、最终结果或产品接线。

[Windows 双流公开 WAV 对照](evidence/windows-dual-public-asr-2026-11-17.md)以同一 C API 识别器的两在线流交错送入两个公开 WAV，结果各自匹配等分块单路对照；未接入 WASAPI 或证明实时会议听记。

2026-11-18 用户选定“Yonder 原生双路采集 + 独立云端流式 ASR”目标路线；MeetMind 集成评估见[拆分研究](../../../../_bmad-output/research-meetmind-meeting-recording-split-2026-11-17.md)及当时提出的 [AD-VI-04](../../../../_bmad-output/planning-artifacts/architecture/architecture-Yonder-2026-09-09/AD-VI-04-CLOUD-MEETING-AUDIO-SPLIT.md)。本 Story 仍为 `design-review`；选型仅允许隔离验证，不表示真实会议音频获准上传。

云端拆分的独立 [OpenSpec Spike](../../../../openspec/changes/vi-s2-cloud-audio-split-spike/proposal.md) 与 [Verification Goal](../../../../openspec/changes/vi-s2-cloud-audio-split-spike/verification-goal.md) 已建立；它只使用公开双路音频，期限 2026-11-24。

[WSL/Linux 本机 WSS 公开音频传输样本](evidence/wsl-public-wss-media-2026-11-18.md)验证了双路帧哈希、无效会话拒绝和停止优先的隔离机制；该样本没有 ASR 或 Windows/macOS 原生端到端证据，不改变 Story 状态。

[模拟媒体时间戳样本](evidence/wsl-public-wss-timestamp-2026-11-23.md)增加逐路倒退帧拒绝；时间戳由公开 WAV 推导，尚未证明原生采集时钟。

[WSL/Linux 本机 WSS 双路流式 ASR 样本](evidence/wsl-public-wss-dual-asr-2026-11-18.md)进一步验证公开音频双流增量结果和输入关闭后的结果一致性；未接真实云服务、原生采集或端点检测，仍不能标听记 ready。

[2026-11-23 公开音频故障复核](evidence/wsl-public-wss-fault-recheck-2026-11-23.md)与[恢复机制样本](evidence/wsl-public-wss-resume-2026-11-23.md)证明单进程测试服务中的状态隔离、队列上限、重复/乱序拒绝及回执丢失后的幂等接续；真实云端仍待验证，Story 状态不变。

[测试服务进程重启样本](evidence/wsl-public-wss-process-restart-2026-11-23.md)证明序列元数据跨进程可读及旧会话安全降级；ASR 流没有恢复，真实云端仍待验证。

[本机 ASR 资源单次样本](evidence/wsl-public-asr-resource-2026-11-23.md)只记录测试进程内存、CPU 和选用模型文件体积，不能推导生产云端成本或容量。

[Windows 公开双路 ASR 资源样本](evidence/windows-public-asr-resource-2026-11-23.md)记录本机进程采样工作集、CPU 和墙钟时间，作为本地小模型对照；未连接 Windows 设备采集或云端服务。

2026-11-26 到期复核：本轮 [AD-VI-03](../../../../_bmad-output/planning-artifacts/architecture/architecture-Yonder-2026-09-09/AD-VI-03-MEETING-AUDIO-ROUTE.md) 与 [AD-VI-04](../../../../_bmad-output/planning-artifacts/architecture/architecture-Yonder-2026-09-09/AD-VI-04-CLOUD-MEETING-AUDIO-SPLIT.md) 因关键证据不足判为 Rejected。Story 继续停留 `design-review`，产品听记未 ready；当前资料作为下轮限时决策的输入，不构成产品实施授权。
