# 公开双路流式 ASR 本机资源单次样本（2026-11-23）

## 方法

在 WSL/Linux 本机，以 GNU `time` 包裹 [公开双路 WSS+ASR 探针](wsl-public-wss-fault-recheck-2026-11-23.md)，固定 `sherpa-onnx==2.0.1`、`numpy==2.3.4`、`websockets==15.0.1`，两条公开 WAV 按每 100 ms 送入。探针还会运行同分块单路基线及第二会话故障检查，因此下列进程 CPU/内存包含这些附加工作、Python/uv 与临时 TLS 测试服务，不能当作单个云端会话的成本。

命令：`/usr/bin/time -f 'maxrss_kib=%M user_sec=%U system_sec=%S elapsed_sec=%e' uv run --with sherpa-onnx==2.0.1 --with numpy==2.3.4 --with websockets==15.0.1 python spikes/meeting-cloud-audio/wss-public-asr-probe.py <模型目录> <公开0.wav> <公开1.wav> --realtime`。退出码 0；两路结果与基线一致。

| 指标 | 单次值 | 解释 |
| --- | ---: | --- |
| 最大 RSS | 136,152 KiB（约 133 MiB） | 整个测试进程及子进程统计，不是稳态服务容量 |
| 用户态 CPU | 20.54 s | 含双路识别、基线重跑与附加会话；多线程 CPU 时间可大于墙钟 |
| 系统态 CPU | 0.42 s | 同上 |
| 墙钟 | 8.21 s | 含进程启动、模型加载和 5.6 秒公开音频节奏 |
| 选用模型文件 | 30,975,688 字节 | encoder int8、decoder、joiner int8、tokens 四文件之和；不含运行库 |
| 首次增量 | 712.493 ms、722.802 ms | 从开始送公开帧至本机收到首个非空结果，非公网 SLA |

该样本只为 CL-08 提供本机资源量级，不证明并发容量、真实云成本、生产模型质量、Windows/macOS 性能或真实会议体验。MeetMind 大文件 Worker 与本地小模型对照仍未完成；CL-08 未 PASS。
