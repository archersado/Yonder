# VI-S2 会议伴听双路技术路线 Spike

关联 Story：[VI-S2](../../../docs/specs/epic-VI/story-VI-S2/README.md)；架构决策：[Proposed AD-VI-03](../../../_bmad-output/planning-artifacts/architecture/architecture-Yonder-2026-09-09/AD-VI-03-MEETING-AUDIO-ROUTE.md)。模块：VI；Architecture Impact：architecture-change（新系统音频采集类别），本 Change 仅限隔离试验，不改变产品状态所有者、协议或持久化。

## 为什么现在做

用户要求优先完成“听记”。VI-S2 现为 design-review，现有 VI-S1 Windows 语音入口不可用，双路系统音频与中文实时转写没有统一原生证据。先固定技术路线与失败门槛，避免以端点可打开或单路语音误称产品 ready。

## 范围

- 固定 Windows WASAPI loopback + 麦克风及 macOS Process Tap + 麦克风统一样本；本机先执行 Windows，不将缺 Mac 环境记 PASS。
- Windows 先做零音频/零正文端点能力探针，再在用户显式启动的受控会话内验证双路采集、时钟、停止和异常释放。
- 对照 VI-S1 已知 Windows `Windows.Media.SpeechRecognition` 失败证据，筛查同一 ASR 是否能对两路中文流提供部分/最终结果；不能则淘汰并另行决策。
- 只保存计数、布尔、耗时、错误码和源码/制品哈希。不写 PCM、转写正文、设备名称或用户私有声音。

## 非范围

不新增产品入口、常驻音频 Worker、语音供应商凭据、会议纪要模型、导出持久化、Gateway 新协议或自动会议检测。没有双平台门槛通过前，VI-S2 不进入产品 Apply。

## 验收

按 [统一样本](sample-catalog.md)与 [delta spec](specs/meeting-audio-route/spec.md)逐项记录 PASS/FAIL/`environment_unavailable`。期限 2026-11-24。任何未授权采集、不能停止、来源串路、正文泄漏或无界缓冲立即淘汰；完整 Story 还须 VI2-01～11 与独立 Verification Goal。
