# VI-S2 会议伴听技术路线隔离探针

[`windows-endpoint-probe.cpp`](windows-endpoint-probe.cpp)只读取默认输出与麦克风端点的 WASAPI 客户端/混音格式，不调用 `Initialize`、`Start` 或 `GetBuffer`，不保存音频、正文、设备名称或标识。运行结果不能证明 loopback 或双路 ASR 已可用。

在本机 Windows Build Tools x64 环境中运行 `build-windows.cmd`，随后运行 `target\windows-endpoint-probe.exe`。二进制在被 Git 忽略的 `target/`；编译不启动采集。实际启动语音或系统声音的后续探针必须有独立显式开始入口和受控时限。

[`windows-dual-capture-probe.cpp`](windows-dual-capture-probe.cpp)默认运行只返回 `authorized_start=false`、`capture_started=false`。只有用户本轮明确执行 `target\windows-dual-capture-probe.exe --authorized-start 5000` 时才打开两个 WASAPI 流，最多允许 10 秒。它不解引用或保存 PCM，只统计帧、包和静音标志；两路都打开才开始，任一路初始化或 Start 失败都会释放已打开的资源。输出不含声音、文字或设备名。这是采集/停止机制诊断，不是 ASR 或正式产品入口。

[`public-asr-smoke.py`](public-asr-smoke.py)固定官方 Windows `sherpa-onnx v2.0.1` 运行库与中文流式 Zipformer 14M 模型归档哈希，仅使用模型包内两个公开 WAV。它调用官方 `sherpa-onnx.exe`，输出退出码、汉字计数、耗时和转写字节哈希，不保存或打印转写正文。下载归档与解压内容仅放在忽略的 `target/asr`；这个离线文件识别样本不证明 WASAPI 实时接线或双路会话。

[`windows-dual-public-asr.cpp`](windows-dual-public-asr.cpp)通过官方 C API 创建一个识别器、两条独立在线流，将模型包内两个公开 WAV 按 1600 帧交错送入，再以相同分块方式各自单独识别作为对照。运行 `build-windows-dual-public-asr.cmd` 编译；传入模型目录与两个 WAV 的 Windows 绝对路径。JSON 只输出解码次数、部分更新次数、结果长度和哈希，不输出正文。`matches_sequential_baseline=true` 只证明此公开样本的流隔离；未连接 WASAPI，未证明实时延迟或最终片段语义。

[`windows-public-asr-resource.ps1`](windows-public-asr-resource.ps1)可用 Windows PowerShell 5.1 运行上述公开双路可执行文件并轮询工作集、CPU 和墙钟时间：`powershell.exe -NoProfile -ExecutionPolicy Bypass -File windows-public-asr-resource.ps1 -Exe <exe绝对路径> -Model <模型目录> -Wav0 <公开0.wav> -Wav1 <公开1.wav>`。不采集设备声音；采样峰值可能低于真实瞬时峰值。见 [Windows 资源证据](../../docs/specs/epic-VI/story-VI-S2/evidence/windows-public-asr-resource-2026-11-23.md)。
