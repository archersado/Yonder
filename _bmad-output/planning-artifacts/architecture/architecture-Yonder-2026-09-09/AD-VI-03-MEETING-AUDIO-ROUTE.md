# AD-VI-03 会议伴听双路音频技术路线 Spike

状态：Rejected（2026-11-26 期限复核；技术准入未通过）
日期：2026-11-17
期限：2026-11-17 至 2026-11-24
关联：VI-S2、AD-VI-01、AD-VI-02、`vi-s2-meeting-audio-route-spike`

2026-11-18 云端识别拆分另见 Proposed [AD-VI-04](AD-VI-04-CLOUD-MEETING-AUDIO-SPLIT.md)。它仅扩展候选筛查，不修改本 ADR 双平台与隐私门禁；MeetMind 文件 Worker 不是实时 ASR 已通过证据。

## 决策问题

VI-S2 增加用户显式启动的麦克风与系统声音双路采集、实时转写和会话记录。现有 VI-S1 只实现 macOS 单轮麦克风语音；Windows 产品入口明确返回不可用，Windows 原生语音候选没有完成识别与停止释放验证。系统声音、双路时钟与保留策略均未定案。不得从单轮语音实现推断会议伴听已可用。

## 候选与边界

- Windows：共享模式 WASAPI render endpoint loopback 加独立 capture endpoint 麦克风。仅在用户明确启动的本轮会话打开；音频留在有界内存中，探针不得保存 PCM 或正文。WASAPI loopback 取得的是输出端点混音，不天然等于“会议对方”；若混入本机麦克风回放或其他应用声音，必须准确标为“系统声音”，不能伪造说话人归属。
- macOS：Core Audio Process Tap 候选与独立麦克风来源。无 Mac 环境时记 `environment_unavailable`，不将 Windows 结果外推。
- ASR：同一候选须证明中文部分/最终结果、双路隔离、有界背压、停止释放和可审计错误；不得复制参考插件密钥。Windows `Windows.Media.SpeechRecognition` 既有未打包候选为 FAIL，不能以端点可打开代替转写可用。
- Application 拥有会话状态、来源、时间线、停止、导出授权和不完整标记；平台 Adapter 只提供音频/ASR 事件，不持有 Agent 任务或文件状态。正文与原始 PCM 不进入日志、任务事件或 Outbox。默认内存会话；用户选择路径并确认后才能导出，另行确认范围后才能向已连接 Agent 请求纪要。

本 Proposed 决策不修改现有产品协议、SQLite、Gateway 或 UI，不开启后台采集。系统声音不可用时允许用户明确选择仅麦克风，不得悄悄改用屏幕录制或虚拟声卡。

ASR 路线的下一候选是有 Windows/macOS、中文与 streaming C API 的 [`sherpa-onnx`](https://github.com/k2-fsa/sherpa-onnx)。Windows Spike 已冻结 v2.0.1 运行库和中文 Zipformer 14M 公开模型归档哈希，模型声明 Apache-2.0；产品许可核查、模型大小、CPU/内存、延迟、实时本机音频接线和最终片段语义仍待验证，不据此接受依赖。[`whisper.cpp` 实时麦克风示例](https://github.com/ggml-org/whisper.cpp/blob/master/examples/stream/README.md)自称简易示例，也只能作为对照，不能代替产品流式证据。若进入产品候选，须经 AD-VI-03 修订，不在本次 Spike 中自动引入。

## 统一样本与淘汰门槛

两平台使用相同语义样本：未授权零采集；显式双路启动；各路独立暂停/恢复；公开测试声音的来源和单调时间戳；静音与无设备区分；设备切换；权限拒绝和运行中撤销；ASR 中文部分/最终结果；网络/ASR失败后可停止并导出标记不完整的已转写内容；停止、窗口关闭和进程退出释放两路；有界内存/队列；导出和发送范围分别确认。Windows另测 WASAPI endpoint 重建、蓝牙通话模式与会议应用；macOS另测 Process Tap 权限、设备路由与会议应用。每项只保存布尔、计数、耗时、错误码及哈希，不保存声音、文字或设备名。

任一平台出现未授权采集、停止后持续采集、来源串路、静音伪造转写、正文泄漏、无界缓冲、不能稳定释放或绕过确认，即淘汰该路线。没有双平台原生证据、真实会议应用或可工作的双路 ASR 时不得 Accepted、不得创建 VI-S2 产品实施 Change 或标 ready。期限到仍缺关键证据则 Rejected；不自动延长。

## 阶段结论

2026-11-17：仅批准能力与机制 Spike。Windows 本机可做无正文端点探针；用户确认本机只做 Windows 测试，目前无 Mac 环境。macOS 统一样本为 `environment_unavailable`。VI-S2 保持 `design-review`，产品听记未 ready。

同日用户明确授权的 [Windows 5 秒双路样本](../../../../docs/specs/epic-VI/story-VI-S2/evidence/windows-dual-capture-2026-11-17.md)证明当前默认 render loopback 与麦克风 capture 可同时启动、收到帧并正常停止；没有内容/来源隔离或转写证据，不改变 Proposed 状态与产品门禁。

[Windows 固定公开音频 ASR 对照](../../../../docs/specs/epic-VI/story-VI-S2/evidence/windows-public-asr-smoke-2026-11-17.md)证明 `sherpa-onnx v2.0.1` 与中文 Zipformer 14M 在两个模型包 WAV 上产生非空中文结果；结果标记 `is_final=false`，尚未证明双路在线流、最终结果语义、资源门槛或产品许可，不接受为 VI-S2 的 ASR 路线定案。

[Windows 公开 WAV 双在线流对照](../../../../docs/specs/epic-VI/story-VI-S2/evidence/windows-dual-public-asr-2026-11-17.md)证明同一 C API 识别器中交错送入的两个独立流，各自结果与等分块单路基线一致，并产生多次部分更新；未证明 WASAPI 实时接线、最终片段语义或资源门槛。Proposed 状态不变。

2026-11-26 期限复核：2026-11-24 截止时仍无 macOS 原生双路、真实会议应用、Windows 采集到双路 ASR 闭环、权限撤销与独立 Verification Goal 通过证据。按本 ADR 的到期门槛，本轮技术准入判为 Rejected；保留已取得的 Windows 机制证据。此结论不撤销用户的产品目标，后续若继续该路线须建立新的有期限决策和验证范围，不能沿用本轮 Proposed 状态接入产品。
