# VI-S2 Windows 公开双路 ASR 单次资源样本

日期：2026-11-23。Windows PowerShell 5.1 启动本机已编译的 `windows-dual-public-asr.exe`，只读取固定模型包内两个公开中文 WAV；不启动 WASAPI，不采集用户声音，不保存或打印转写正文。

## 方法与结果

使用 [`windows-public-asr-resource.ps1`](../../../../../spikes/meeting-listen/windows-public-asr-resource.ps1)传入本机可执行文件、模型目录及 `test_wavs/0.wav`、`1.wav` 的 Windows 绝对路径。脚本每约 10 ms 轮询进程工作集，记录观察到的最大值；同时记录进程 CPU 时间和墙钟时间，要求原有双路结果与单路基线一致。可执行文件 SHA-256：`8d6287d3fe4e366a8e71cb1c03a9ec8671745842ff0862c2b9452044a2bf54d5`；测量脚本 SHA-256：`6008a0f95756b806cabd1dd90042fd8683f88bb4714274b15ae13abdb36a7a0f`。输入与模型制品哈希见 [`asr-manifest.json`](../../../../../spikes/meeting-listen/asr-manifest.json)。

```json
{"schema_version":"yonder-windows-public-asr-resource/v1","platform":"windows","public_audio_only":true,"asr_baseline_matched":true,"process_exit_code":0,"sampled_peak_working_set_bytes":93732864,"process_cpu_ms":4046.875,"wall_ms":1962.719,"standard_error_bytes":0,"production_capacity_proven":false,"admission_ready":false}
```

采样工作集约 89.4 MiB，可能漏掉轮询间的瞬时峰值。单次运行包含模型加载和双路识别，未模拟真实时间流速、并发或云网络。此结果只为 CL-08 提供 Windows 本地小模型资源对照，不代表云端 ASR 成本，也不证明 Windows 原生采集到云端转写的闭环。AD-VI-04 保持 Proposed。
