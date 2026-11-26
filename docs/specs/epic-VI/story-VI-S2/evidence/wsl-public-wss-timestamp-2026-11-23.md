# VI-S2 公开音频双路时间戳机制样本

日期：2026-11-23。环境：WSL/Linux，本机回环 TLS WebSocket 测试服务。只使用模型包公开 WAV，不涉及用户录音或产品 Connector。

## 运行

```bash
uv run --with websockets==15.0.1 python spikes/meeting-cloud-audio/wss-public-media-probe.py spikes/meeting-listen/target/asr/sherpa-onnx-streaming-zipformer-zh-14M-2023-02-23/test_wavs/0.wav spikes/meeting-listen/target/asr/sherpa-onnx-streaming-zipformer-zh-14M-2023-02-23/test_wavs/1.wav
```

探针 SHA-256：`d94c351c888e1b9a4c26810c033e11c3e756619171ad8eb7ccb18e2f294a4323`。公开 WAV SHA-256：`668bf8df51a10027b84d5d8816a1ce11ae93545538dc05cfe2aa6811d399c250`、`30edbabea84ca4c076f5b43bb44495f436f6711319c32a200d3fc5c67c1fee1d`。

```json
{"admission_ready":false,"asr_connected":false,"backward_timestamp_rejected":true,"lane_frame_counts":[57,52],"loopback_tls":true,"max_media_queue":8,"platform":"linux","public_audio_only":true,"queue_limit":8,"queue_overflow_rejected":true,"queued_after_stop":7,"reconnect_without_state_rejected":true,"recovery_protocol_ready":false,"schema_version":"yonder-public-media-wss-probe/v1","stop_ack_ms":6.575,"stop_preempted_queued_media":true,"synthetic_media_timestamps":true,"transcript_saved":false,"two_lane_hash_match":true,"unauthorized_rejected":true}
```

媒体帧增加逐路时间戳字段。此值由公开 WAV 每 1600 个采样点推导，每帧相隔 100 ms，是模拟媒体时间线，**不是 Windows/macOS 原生单调时钟采样**。测试服务在正确序列后收到等于上帧的时间戳，返回 `timestamp_invalid`，且该帧不进入计数。正常两路帧哈希、停止优先和背压检查仍通过。

这只为 CL-02 提供本机协议机制证据，不证明真实采集时间戳、时钟漂移、跨设备同步或云端处理。AD-VI-04 保持 Proposed，独立 Verification Goal 未通过。
