# 公开双路 WAV 本机 WSS 流式 ASR 对照（2026-11-18）

## 范围

WSL/Linux 上使用 `sherpa-onnx==2.0.1`、`numpy==2.3.4`、`websockets==15.0.1`；模型为先前冻结归档中的中文 Zipformer 14M。客户端仅将模型包自带 `0.wav`、`1.wav` 按 1600 帧分路发送到本机回环 TLS WebSocket 测试服务。每路建立独立 OnlineStream，逐帧 `accept_waveform` 和解码；输入关闭后另送尾部静音并读取结果。服务把此结果作为测试协议的 `final`，不宣称模型内建端点检测已产生独立最终片段。未采集用户声音，未打印或保存转写正文。

公开输入与模型归档哈希见 [WSS 传输证据](wsl-public-wss-media-2026-11-18.md)和 [`asr-manifest.json`](../../../../../spikes/meeting-listen/asr-manifest.json)。探针源码 SHA-256：`1ee311c21b774c8cc44aa200904ad99dc5490dee8781b510143b4d8917081a62`。

## 结构化结果

固定相对路径参数、加 `--realtime` 按每 100 ms 送一帧的运行退出码 0，输出：

```json
{"admission_ready":false,"both_final_nonempty":true,"final_matches_sequential_baseline":true,"final_sha256":["e278f706a020286848176f4963f665f0b528db3a4f2625ecf72ad301e71aef3f","46ff345f382ded75fd7a856ad8e97db0004ace68e8d5225797d2ebd1740b6d3f"],"first_partial_ms":[710.109,720.377],"lane_frame_counts":[57,52],"max_frame_ack_ms":21.465,"partial_frame_counts":[50,45],"partial_update_counts":[11,12],"platform":"linux","public_audio_only":true,"realtime_paced":true,"roundtrip_ms":5653.89,"schema_version":"yonder-public-wss-dual-asr-probe/v1","service_final_after_input_closed":true,"sherpa_onnx_version":"2.0.1","transcript_saved":false,"wss_loopback_tls":true}
```

首次使用相对模型路径时，底层模型加载返回 `Protobuf parsing failed`；改为解析绝对路径后样本通过，源码已固定入口路径解析。`first_partial_ms` 是本机短公开音频的单次可见增量时间，`max_frame_ack_ms` 是本次逐帧最大确认时间；它们不是公网或真实会议 SLA。两路结果哈希与同一 Python C API、相同分块方式的单路基线一致；不代表来源中一定只有会议参与者。

## 结论边界

本样本只部分覆盖 CL-02/03：WSS 经过公开音频的双路模型隔离、增量更新、输入关闭后结果可用。按每 100 ms 送入公开帧只覆盖隔离环境中的实时节奏，仍未测真实会议音频、系统调度抖动或公网网络。没有 Windows/macOS 原生双路采集、生产身份、断线恢复、租户隔离、长期内存/成本和端点检测；CL-03 的真实会议最终片段语义未通过，AD-VI-04 继续 Proposed。

Windows PowerShell PATH 查询只返回 `WindowsApps\python.exe` 别名，未发现可直接运行该 Python 样本的 `py`/`uv` 命令；因此 Windows 本地 WSS+ASR 样本为 `not_run`，不能把 WSL/Linux 结果算作 Windows 原生验证。
