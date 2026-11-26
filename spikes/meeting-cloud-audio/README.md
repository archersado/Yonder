# VI-S2 公开音频 WSS 传输隔离样本

`wss-public-media-probe.py` 只读取模型包自带的两个公开 16 kHz 单声道 WAV，在本机回环地址启动临时 TLS WebSocket 测试服务，验证未授权拒绝、双路逐帧序列与内容哈希、8 帧有界排队和停止优先。证书仅存在于临时目录并在退出时删除。服务是测试替身，不是 Yonder 产品 Gateway，也没有 ASR 模型、真实云网络或用户录音。

2026-11-23 此样本增加由公开 WAV 采样点推导的逐路模拟时间戳及倒退拒绝；它不是原生采集时钟。见 [时间戳证据](../../docs/specs/epic-VI/story-VI-S2/evidence/wsl-public-wss-timestamp-2026-11-23.md)。

依赖固定 `websockets==15.0.1`。示例：`uv run --with websockets==15.0.1 python spikes/meeting-cloud-audio/wss-public-media-probe.py <公开0.wav> <公开1.wav>`。输入必须是模型包公开 WAV；程序不打印或保存音频与转写正文，只输出计数、布尔和耗时。本机 WSL/Linux 样本见 [结构化证据](../../docs/specs/epic-VI/story-VI-S2/evidence/wsl-public-wss-media-2026-11-18.md)。

`wss-public-asr-probe.py` 在相同本机 TLS 测试连接上接入固定 `sherpa-onnx==2.0.1` 和 `numpy==2.3.4`，为两个来源创建独立流，逐帧解码；在输入关闭后发出测试服务定义的最终结果，并与等分块单路基线比较。运行 `uv run --with sherpa-onnx==2.0.1 --with numpy==2.3.4 --with websockets==15.0.1 python spikes/meeting-cloud-audio/wss-public-asr-probe.py <模型目录> <公开0.wav> <公开1.wav> --realtime`，可按每 100 ms 的音频节奏发送。不打印或保存正文。见 [双路识别证据](../../docs/specs/epic-VI/story-VI-S2/evidence/wsl-public-wss-dual-asr-2026-11-18.md)。该测试服务没有生产身份、租户隔离、真实云网络或模型端点检测，不可直接部署。

2026-11-23 [故障复核](../../docs/specs/epic-VI/story-VI-S2/evidence/wsl-public-wss-fault-recheck-2026-11-23.md)新增每连接状态隔离、重复/乱序拒绝、满队列拒绝与首帧在途时的停止优先。断线后重连不会盲目接续，但尚无确认序列查询或恢复协议；不得以本测试替代云端产品链路。

`wss-public-resume-probe.py` 进一步用公开 WAV 前两帧测试回执丢失后的连续序列查询、重复幂等，以及服务端会话丢失后的显式 `lost`。运行 `uv run --with websockets==15.0.1 python spikes/meeting-cloud-audio/wss-public-resume-probe.py <公开0.wav>`。该进程只在内存中保存临时序列和哈希，不能证明服务重启后的持久恢复；见 [恢复证据](../../docs/specs/epic-VI/story-VI-S2/evidence/wsl-public-wss-resume-2026-11-23.md)。

`wss-public-process-restart-probe.py` 以公开 WAV 和两个独立测试服务进程检验重启后的安全降级：首进程确认一帧后强制终止，新进程只从临时 SQLite 读取序列元数据，旧会话返回 `lost`，客户端改建新片段，不自动补传旧会话音频。运行 `uv run --with websockets==15.0.1 python spikes/meeting-cloud-audio/wss-public-process-restart-probe.py <公开0.wav>`。它不恢复 ASR 流，也不证明真实云端持久化；见 [进程重启证据](../../docs/specs/epic-VI/story-VI-S2/evidence/wsl-public-wss-process-restart-2026-11-23.md)。
