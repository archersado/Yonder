# VI-S2 Spike 设计

## 边界

独立探针不链接产品 Gateway、SQLite 或桌宠，不采集真实会议正文。Windows 本机只读阶段可以枚举默认 render/capture endpoint 并调用 `IAudioClient::GetMixFormat`；这只证明端点可访问，不打开流。主动采集阶段必须经本轮显式 `--authorized-start`，单次最长 10 秒，仅统计帧数、静音标志、峰值队列容量、单调时钟、停止耗时及 HRESULT，所有 PCM 当场丢弃。没有授权参数的启动路径不得调用 `IAudioClient::Start`。

## 候选执行

Windows render endpoint 使用共享模式 `AUDCLNT_STREAMFLAGS_LOOPBACK` 和 `IAudioCaptureClient`，麦克风使用独立 capture endpoint。各路独立启动/停止，输出只带来源枚举和统计。loopback 代表系统混音，不把它翻译为会议对方身份。macOS 候选使用 Process Tap；无环境时跳过执行并记环境不可用。

ASR 是独立决策门槛：公开中文测试句必须同时对两路获得可辨部分/最终结果，且无供应商硬编码密钥。已有 Windows 单轮原生候选失败，不以端点能力检查代替该门槛。时间线、导出、向 Agent 发送均属于后继产品 Change。

## 失败与证据

探针失败只输出稳定 HRESULT/阶段，不输出设备名、音频或正文；任一端点失败不得假报双路可用。窗口关闭、停止、权限/设备变化必须最终停掉两路。每平台产出统一样本 ID、源码与工具链/二进制哈希、结构化结果；缺 Mac 环境为 `environment_unavailable`。
