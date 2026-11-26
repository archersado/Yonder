# MeetMind 会议录音接入 Yonder 的本地与云端拆分方案

日期：2026-11-17。状态：提案，未实施。依据为本机 `D:\workspace\MeetMind-完整源码与迁移资料-20261102-204333` 与 Yonder VI-S2 设计和 AD-VI-03；未运行 MeetMind 生产端到端测试。

## 源码事实

1. MeetMind Windows `windows_capture.py` 的 `WindowsCaptureManager` 用 `soundcard` 获取默认麦克风与扬声器回环，并支持开始、暂停、恢复、停止及心跳超时（112–269 行）。默认录音循环把两路按固定权重混成单声道 WAV（290–357 行），故不能原样满足 Yonder 的来源独立标注。
2. `independent_audio.py` 支持已录制双声道 PCM16 WAV 拆轨后分别转写、再按时间排序（16–24、38–134 行）。这是离线文件路径，不是现有默认采集路径。
3. `transcribe_worker.py` 以音频文件路径和结果路径启动，调用 FunASR `model.generate(input=文件路径)`（1533–1588、1685–1698 行）；其 daemon 消费请求文件（1454–1505 行）。现有实现不能直接充当逐帧实时识别服务。
4. `server.py` 通过子进程调用打包 ASR Worker，支持双轨文件路径（4987–5000、5280–5298 行）。Edge Fabric `recording_uploads.py` 有分块、哈希、断点和 S3 存储原语（21–25、78–130、186–213 行）；它不等于已有云端实时 ASR。
5. 交付目录的 ASR ZIP 实测 3,219,924,206 字节。ZIP 内模型约 2.80 GB 压缩后，运行库 `_internal` 约 268 MB，Worker EXE 约 73 MB；这是把推理从端侧移走的主要体积收益，不能把整个 MeetMind 安装包体积等同于 Yonder 将来的体积。
6. Yonder Architecture Spine 只允许主动建立单一 WSS 云端连接，不实现云端服务；当前 `apps/` 和 `crates/` 未发现 WebSocket 客户端实现或 `tungstenite` 依赖，不能把规划中的 WSS 当成现成底座。VI-S2 Proposed AD-VI-03 只授权隔离 Spike，产品双路、双平台与隐私门禁未通过。变更云端音频协议、状态所有者或持久化必须先修订 Architecture Decision。
7. VI-S1 仍为 `implementing`，Windows 既有系统语音候选为 FAIL；VI-S2 当前 Windows 探针仅证明当前设备双路启动/停止和公开 WAV 的 ASR 双流隔离，未打通本机采集到实时识别。产品依赖门禁不能用 MeetMind 代码存在来关闭。

## 建议边界

集成可行性判断：**能复用设计和部分算法，不能原样嵌入 MeetMind 整套产品**。`windows_capture.py` 可供 Windows 原生采集适配参考，`independent_audio.py` 可供分路结果校验参考，`recording_uploads.py` 可供云端分块完整性参考；三者都需要按 Yonder 的 Rust Application/Adapter、权限和协议边界重做接线。MeetMind 的文件 Worker 可独立部署作为会后精修候选，不满足实时流式验收；Flutter 客户端、local HTTP 服务和本地知识库不进入 Yonder。当前 `test_windows_capture.py` 使用 FakeDevice 验证路由/停止等逻辑，不能代替 Yonder 的 Windows/macOS 原生设备 E2E。

| 位置 | 职责 |
| --- | --- |
| Yonder 桌面端 | 用户手动开始/停止；Windows WASAPI、macOS 原生双路采集；每路暂停、来源和时间戳；本地有界缓冲、传输状态、错误和不完整标记；转写结果展示；用户明确导出。默认不落原始音频。 |
| 独立云端会议音频服务 | 接收经身份绑定的双路音频分块；分路流式 ASR；结束后可选高精度复核；返回带来源、区间、版本和 final 标记的片段。模型及 FunASR/PyTorch/其他候选运行库部署在这里。 |
| 外部 Agent | 用户确认发送范围后，经既有 Gateway 获取转写并生成纪要、行动项；Yonder 不内置慢脑规划器。 |

控制面计划沿 Yonder 的 Agent Gateway 与单一主动 WSS，但该 Connector 尚待实现和验收。音频数据是否能复用同一物理 WSS 必须以优先级、背压和吞吐压测定案；若复用，应作为有界、低优先级的独立逻辑流，防止阻塞任务取消与用户输入。音频、转写正文不写任务事件、Outbox 或日志；任务事件只放状态、计数和不含正文的错误码。若压测证明单连接不适合音频传输，必须先修订 Architecture Decision，才考虑另一个由客户端主动发起的上传通道。Edge Fabric 的分块/S3 代码只能作为云端服务的存储参考，不能直接嵌进 Yonder 桌面端或把其 HTTP API 作为已批准协议。

## 分阶段实施建议

1. **离线基线**：仅用公开样本打通云端文件上传和 MeetMind ASR Worker，比较质量、时延、成本及结果格式；不采集用户声音，也不宣称实时听记。用户真实录音仍按默认不落盘设计；若要保留原音用于精修，先设计单独的显式授权与留存策略。重点验证上传确认、哈希、取消、清理和无重复任务。
2. **实时 MVP**：独立云端流式 ASR 实现逐路 partial/final；Yonder 只上传用户已授权会话的音频分块，按 `session_id + lane + sequence + monotonic_timestamp` 对齐，断线显示缺口，不能静默补写或把系统混音称为会议对方。云端不默认保存原始音频。
3. **可选精修**：用户另行确认后，云端对已结束录音运行 MeetMind 文件 Worker 做高精度复核；更新转写版本但保留原始片段和差异。纪要仍由外部 Agent 完成。

## 门禁与验收

- 先修订 AD-VI-03，明确云端音频协议、模型/数据归属、授权、留存和失联策略，再更新 VI-S2 三份 Story 设计与 OpenSpec；产品代码后置。
- Windows 与 macOS 各用相同公开样本及真实会议应用验证：两路来源隔离、部分/最终片段、暂停恢复、设备切换、停止释放、断网与背压、权限撤销、内存/网络预算。当前只有 Windows 机制探针，macOS 环境不可用。
- 云端验证租户/会话隔离、分块顺序与去重、服务崩溃恢复、删除与留存、审计不含音频或转写正文；原始音频和纪要发送分别需要明确授权。
- 对比云端 ASR 与本地小模型候选的中文质量、首字/最终延迟、CPU/内存、网络消耗和离线体验；再决定最终模型。MeetMind 现有 Worker 适合离线精修候选，不能直接证明实时目标。

## 协议草案与故障语义

以下字段是设计建议，尚非已接受协议。创建会话携带 `session_id`、设备/用户身份、授权的音源列表、模型路线、采集开始时间和会话期限。音频帧携带 `lane`（`microphone` 或 `system`）、单路递增 `sequence`、单调时间戳、编码/采样格式、帧时长、数据长度和可校验摘要；云端回执只确认已接收的连续序列，不把收到等同于已转写。转写片段携带来源、开始/结束时间、片段 ID、`partial`/`final`、修订号和模型版本；同一片段的最终版本不可被较旧 partial 覆盖。

暂停一路时明确发 `lane.paused`，停止时发送每路最后序列和 `session.stop`；停止确认、云端超时和 UI 状态需区分。网络断开时本地只保留有界短时内存缓冲，超过上限丢弃并显示明确缺口；不自动把未授权或过期音频补传，不因云端失联继续无限采集。云端若已接收但回执未知，按序列查询后才能重发；发送纪要仍需用户再次确认转写范围。会话结束时默认删除云端原始音频缓冲，留存时间、异步清理与用户删除请求须在 ADR 明确。

## 拆分实施包与完成条件

| 顺序 | 交付包 | 完成条件 |
| --- | --- | --- |
| A | AD-VI-03 修订与云端部署边界决策 | 明确谁运营云端服务、音频上传授权、数据驻留/保留、单 WSS 是否复用及断网行为；未通过则不生成产品 Change。 |
| B | 传输与模型双 Spike | 一组公开双路样本比较单 WSS 复用与候选传输；MeetMind 文件 Worker 只作离线基线，另选流式 ASR 候选；记录端侧安装大小、时延、内存、带宽、成本与失败数据。 |
| C | VI-S2 Story 与 OpenSpec 更新 | 将新来源、协议、错误/权限、UI 和验收映射写入三份设计及 Change，协议类型从 Rust 生成；不另起第二套 Agent Gateway。 |
| D | 本地采集 Adapter 与云端音频服务 | Windows/macOS 分别原生采集；Application 管会话状态，云端管推理会话；用公开音频先验证，再由用户手动开始真实采集。 |
| E | 独立 Verification Goal | 两平台完整原生证据、真实会议应用、来源隔离、暂停/停止、故障与隐私测试通过，才能声明听记 ready。当前 Mac 环境不可用，E 无法完成。 |

不建议直接移植 MeetMind 的 `server.py`、Flutter 客户端、本地 HTTP 服务、完整知识库或打包后的 3.22 GB ASR Worker 到 Yonder；它们会复制本地状态和服务边界。可借鉴 `WindowsCaptureManager` 的设备/心跳故障处理、`independent_audio.py` 的双轨结果校验，以及 `recording_uploads.py` 的分块完整性与幂等设计，但需分别以 Yonder 的原生 Adapter、协议和云端服务重实现。

2026-11-18 方案推进：已建立 Proposed AD-VI-04 与 `vi-s2-cloud-audio-split-spike`。当前仅完成静态源码核对、边界及样本设计，未运行云端传输或真实会议音频测试。Yonder 全局 `scripts/check_architecture.py` 仍因本分支未改动的 CU-S4 产品需求标题缺失而失败；本次新文档链接目标检查及 `git diff --check` 通过，不把全局门禁报告为通过。
