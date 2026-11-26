# AD-VI-04 会议音频本地采集与独立云端流式识别

状态：Rejected（2026-11-26 期限复核；技术准入未通过）
日期：2026-11-18
期限：2026-11-18 至 2026-11-24
关联：VI-S2、AD-VI-03、[MeetMind 拆分研究](../../../../_bmad-output/research-meetmind-meeting-recording-split-2026-11-17.md)

用户于 2026-11-18 明确选定“Yonder 原生双路采集 + 独立云端流式 ASR”为目标路线。路线方向已确定；本 ADR 的技术准入仍是 Proposed，缺少传输、模型、双平台与隐私证据时不得接产品或标 ready。

## 决策问题与证据

用户希望评估 MeetMind 会议录音接入 Yonder，并把较大的端侧服务拆到云端。MeetMind 当前交付的 ASR ZIP 为 3,219,924,206 字节；默认 Windows 捕获将麦克风与系统回环混成单声道 WAV，文件 ASR Worker 以完整音频路径推理。其双轨分离、分块完整性、故障处理可作参考，但不能直接视为 Yonder 实时、双平台、轻量客户端的已验证实现。Yonder 当前代码尚无可复用的云端 WebSocket Connector；Architecture Spine 中单一主动 WSS 是目标约束，不是已经通过的运行证据。

## 候选选择

| 候选 | 收益 | 主要代价 | 当前意见 |
| --- | --- | --- | --- |
| 原样随 Yonder 安装 MeetMind 桌面、Python/FunASR/模型 | 最接近已有文件转写 | 大安装包、重复本地 HTTP/API/状态、默认混音、Windows 路线 | 淘汰为产品集成方案 |
| Yonder 原生双路采集 + 本地小模型 | 离线可用、音频不出设备 | 端侧模型和 CPU/内存仍需预算，质量待比 | 只作质量/资源基线，不作为目标产品路线 |
| Yonder 原生双路采集 + 独立云端流式 ASR | 减小端侧包，支持按需算力 | 连接、隐私、延迟、成本和离线缺口 | 用户选定目标路线，技术准入待验证 |
| 会后上传完整录音给 MeetMind 文件 Worker | 可复用既有高精度链路 | 不是实时；须用户单独同意保留/上传原音 | 仅作离线质量基线；不是本轮产品范围 |

## 拟定责任边界

- Yonder Application 是会话状态、用户授权、音源开关、时间线、不完整标记、导出与向 Agent 发送范围的唯一所有者。Windows/macOS Adapter 只提供原生麦克风与系统声音事件，不能拥有会议状态或写文件。系统回环始终标为“系统声音”，不推断为会议对方。
- 独立部署的云端会议音频服务拥有模型、推理会话和短生命计算缓冲；Yonder 只实现云端客户端 Connector。云端服务代码和凭据不放进桌面包，不在 Yonder 内提供公网服务。纪要由已连接外部 Agent 经既有 Agent Gateway 处理。
- 原始 PCM、压缩音频和转写正文不得写入 Agent 任务事件、Outbox 或日志。默认音频只在本地及云端有界内存中短暂存在；若用户要求会后精修或保留，另行定义显式授权、存储时限、删除及审计，不能由录音开始授权推导永久留存。
- 现有 Gateway 的 `AgentRequest + AuthContext` 处理 Agent 控制与任务请求；音频是新媒体协议，不能伪装成普通 `agent.input` 或任务事件。首选在同一主动 WSS 上协商版本化媒体逻辑流，独立优先级和背压；若压测失败，另发 ADR 决定是否改变“单一 WSS”约束，禁止暗加第二连接。

## 失联与安全语义候选

媒体流按 `session_id + lane + sequence + monotonic_timestamp` 识别，逐路确认连续接收序列。收到不等于转写完成，片段使用稳定 ID 与 `partial/final` 修订号。网络或云端故障时，停止控制必须本地优先；有界内存缓冲用尽即丢弃并标记缺口，不无限落盘或自动补传。回执未知时先查询云端连续序列，再决定是否重送；不得把未知提交当成功。云端只接收与本轮用户授权、设备身份和来源匹配的帧；租户和会话隔离由云端验证。

## 接受门槛与未决项

本 ADR 只有在 VI-S2 同一统一样本上取得 Windows/macOS 双路原生采集、流式中文 partial/final、来源隔离、独立暂停/恢复、停止释放、断网/背压、权限撤销、实际会议应用和双平台截图或结构化日志证据，并完成独立 Verification Goal 后才可 Accepted。云端还须证明身份/租户隔离、无正文日志、缓冲清理、容量限制与成本；比较本地小模型、云端流式候选和 MeetMind 文件基线的质量、首字/最终延迟、端包大小及网络消耗。用户目前只有 Windows 环境，macOS 为 `environment_unavailable`，不能据 Windows 子范围关闭 ADR。

未决：云端由哪个平台运营、真实音频上传的会话授权方式、数据驻留与留存时限、单 WSS 是否能承载媒体及控制优先级、流式模型选型与许可、断网时的停止/缺口行为。用户已选云端目标路线，因此本地小模型不再是产品替代路线；可保留为对照样本。未决项在 Spike 中量化，不以本 Proposed 文档默认为真实音频已获上传授权。期限到缺关键证据时标为 Rejected 或重新形成有期限的决策，不自动延长。

## 阶段证据

2026-11-18 [WSL/Linux 本机 WSS 公开音频样本](../../../../docs/specs/epic-VI/story-VI-S2/evidence/wsl-public-wss-media-2026-11-18.md)验证无效会话拒绝、两路逐帧哈希一致和小队列内停止先于余下媒体发送。它是本机回环测试替身，没有接云端 ASR、产品 Connector 或 Windows/macOS 原生采集；不改变 Proposed 状态。

2026-11-23 [模拟媒体时间戳样本](../../../../docs/specs/epic-VI/story-VI-S2/evidence/wsl-public-wss-timestamp-2026-11-23.md)验证同一帧格式的逐路倒退拒绝。时间戳从公开 WAV 采样位置推导，不是原生单调时钟；CL-02 仍未 PASS。

同日 [WSL/Linux 本机 WSS 双路流式 ASR 样本](../../../../docs/specs/epic-VI/story-VI-S2/evidence/wsl-public-wss-dual-asr-2026-11-18.md)使用 sherpa-onnx 2.0.1 与固定公开中文模型，两路都产生多次增量结果，输入关闭后的结果分别匹配同分块单路基线。测试服务的 `final` 是输入关闭后的协议语义，不是已验证的模型端点检测。仍无真实云网络或双平台产品证据，状态保持 Proposed。

2026-11-23 [本机故障复核](../../../../docs/specs/epic-VI/story-VI-S2/evidence/wsl-public-wss-fault-recheck-2026-11-23.md)修正测试服务跨连接共享状态问题，证明第二会话独立、重复/乱序帧拒绝、队列满时拒绝与停止优先。断线重连缺确认序列查询及恢复协议，CL-05 不通过；距本 ADR 期限一天，真实云网络、Windows/macOS 原生和独立验证仍缺。不得以本机机制样本提升为 Accepted。

同日 [恢复机制样本](../../../../docs/specs/epic-VI/story-VI-S2/evidence/wsl-public-wss-resume-2026-11-23.md)证明单进程内回执丢失可先查连续序列再幂等继续，服务端会话丢失须显式 `lost` 并标记缺口。它不证明云端进程崩溃后的持久状态或模型流重建，CL-05 仍未 PASS，Proposed 状态不变。

[两进程重启样本](../../../../docs/specs/epic-VI/story-VI-S2/evidence/wsl-public-wss-process-restart-2026-11-23.md)在测试进程被终止后由新进程读取临时 SQLite 序列元数据，返回旧会话 `lost`，随后可建立新片段。该样本没有恢复 ASR 模型流，也没有验证生产云端确认与推理原子性；CL-05 仍仅部分覆盖。

[本机资源单次样本](../../../../docs/specs/epic-VI/story-VI-S2/evidence/wsl-public-asr-resource-2026-11-23.md)记录整个 WSL/Linux 测试进程最大 RSS 约 133 MiB、选用模型文件约 31 MB；样本还包含基线重跑与附加会话，不能推导生产并发容量或成本。CL-08 仍未 PASS。

[Windows 原生进程资源单次样本](../../../../docs/specs/epic-VI/story-VI-S2/evidence/windows-public-asr-resource-2026-11-23.md)对同一公开双路 WAV 测得轮询工作集约 89.4 MiB、进程 CPU 约 4.05 秒、墙钟约 1.96 秒。这是本地小模型对照，不是云端容量或真实会议流式延迟；CL-08 仍未 PASS。

2026-11-26 期限复核：2026-11-24 截止时仍无真实云网络与产品 Connector、云端身份/租户隔离及清理证据、Windows/macOS 原生闭环、三候选完整对照和独立 Verification Goal 通过结果。按本 ADR 的到期门槛，本轮云端拆分技术准入判为 Rejected。用户选定的目标方向保留为后续候选；本结论只禁止以本轮不完整 Spike 证据宣称路线已可接入产品。再次推进须形成新的有期限决策，不自动续期。
