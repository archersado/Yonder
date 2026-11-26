# VI-S2 云端音频拆分技术 Spike

关联 [Story VI-S2](../../../docs/specs/epic-VI/story-VI-S2/README.md)、[Proposed AD-VI-04](../../../_bmad-output/planning-artifacts/architecture/architecture-Yonder-2026-09-09/AD-VI-04-CLOUD-MEETING-AUDIO-SPLIT.md) 和 [拆分研究](../../../_bmad-output/research-meetmind-meeting-recording-split-2026-11-17.md)。模块：VI。Architecture Impact：architecture-change（候选媒体协议、云端责任边界）；本 Change 只做隔离 Spike，不修改产品协议、Gateway、持久化或 UI。

## 问题与期限

用户已选定“Yonder 原生双路采集 + 独立云端流式 ASR”为目标路线。MeetMind ASR 交付 ZIP 约 3.22 GB，现有 Worker 基于完整音频文件，不直接满足 Yonder 轻量端侧实时听记。Yonder 目标单一主动 WSS Connector 尚未有可复用的代码实现。需在 2026-11-24 前用公开样本验证该选定路线，判明 MeetMind 哪部分可借鉴，以及是否需要改变传输架构。

## 范围

- 冻结 MeetMind 源码/交付制品引用与哈希，记录默认混音、双轨文件处理、Worker 和云端分块存储的真实边界。
- 使用同一公开双路中文样本验证云端流式候选的结果格式、安装体积、首字/最终延迟、资源与成本；MeetMind 文件 Worker 与本地小模型仅作对照，不再进行产品路线选择。无法运行的候选标 `environment_unavailable` 或 `not_run`，不得推断质量。
- 单一主动 WSS 的媒体逻辑流做离线或隔离压测：控制优先级、背压、序列确认、断线缺口与停止。Gateway 尚未实现时只允许隔离传输样本，不接产品 Agent 会话。
- 云端服务单独部署边界、身份/租户隔离和默认无原音留存策略；只用公开音频。Windows/macOS 原生采集沿用 AD-VI-03 的统一样本及各自证据。

## 非范围

不上传真实会议录音，不部署生产云服务，不复制 MeetMind 本地 HTTP/Flutter/知识库，不在 Yonder 安装大 ASR 包，不改变 `agent.input` 或任务 Outbox，不声明听记 ready。用户真实音频处理的授权和留存由后继产品设计明确。

## 输出与门槛

按[统一样本](sample-catalog.md)记录 PASS/FAIL/`environment_unavailable`/`not_run`，输出模型/制品哈希、资源与延迟测量方法、协议选择建议和 AD-VI-04 修订意见。任一候选出现无授权上传、音频/转写泄漏、控制消息被媒体阻塞、无界缓存、跨租户串流或停止后继续采集，即淘汰。双平台与独立 Verification Goal 未通过前，AD-VI-04 不得 Accepted，也不得创建 VI-S2 产品实施 Change。
