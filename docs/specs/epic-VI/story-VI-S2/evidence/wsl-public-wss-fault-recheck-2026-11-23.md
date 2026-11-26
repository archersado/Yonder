# 公开音频 WSS 隔离故障复核（2026-11-23）

## 范围与环境

在 WSL/Linux 本机回环 TLS 测试服务运行固定公开中文 WAV；仅测试传输和流式 ASR 样本，不采集用户声音、不连接 Yonder 产品 Gateway 或真实云端。模型、公开 WAV 归档见 [ASR 清单](../../../../../spikes/meeting-listen/asr-manifest.json)。依赖固定 `websockets==15.0.1`、`sherpa-onnx==2.0.1`、`numpy==2.3.4`。源码 SHA-256：媒体样本 `a302a1b7bccf572bdf4a11e5f491e56147740699f51aee59167413d6bbcaa323`，ASR 样本 `b6866975c92ee66a51bbbc0a808b5c327b4242f33b440e36e76639e9b71d953c`。

## 结果

两探针均退出 0。媒体探针结果：

```json
{"admission_ready":false,"asr_connected":false,"lane_frame_counts":[57,52],"loopback_tls":true,"max_media_queue":8,"platform":"linux","public_audio_only":true,"queue_limit":8,"queue_overflow_rejected":true,"queued_after_stop":7,"reconnect_without_state_rejected":true,"recovery_protocol_ready":false,"schema_version":"yonder-public-media-wss-probe/v1","stop_ack_ms":4.264,"stop_preempted_queued_media":true,"transcript_saved":false,"two_lane_hash_match":true,"unauthorized_rejected":true}
```

ASR 探针结果：

```json
{"admission_ready":false,"both_final_nonempty":true,"duplicate_rejected":true,"final_matches_sequential_baseline":true,"final_sha256":["e278f706a020286848176f4963f665f0b528db3a4f2625ecf72ad301e71aef3f","46ff345f382ded75fd7a856ad8e97db0004ace68e8d5225797d2ebd1740b6d3f"],"first_partial_ms":[707.742,716.712],"lane_frame_counts":[57,52],"max_frame_ack_ms":10.798,"out_of_order_rejected":true,"partial_frame_counts":[50,45],"partial_update_counts":[11,12],"platform":"linux","public_audio_only":true,"realtime_paced":true,"roundtrip_ms":5640.652,"schema_version":"yonder-public-wss-dual-asr-probe/v1","second_session_isolated":true,"service_final_after_input_closed":true,"sherpa_onnx_version":"2.0.1","transcript_saved":false,"unauthorized_rejected":true,"wss_loopback_tls":true}
```

ASR 样本改为每连接独立序列与两在线流。第二连接从零开始；重复和乱序帧被拒绝。媒体测试队列最多 8 帧，第 9 帧入队失败；用户停止请求发生在首帧在途时，确认后优先发停止，队列剩余 7 帧未继续发送。本机 4.264 ms 停止确认是单次回环结果，不代表公网或产品上限。

连接断开后重连并发送序列 1 时，测试服务从零开始并拒绝该帧，未发生盲目重放；但服务没有持久化会话、确认序列查询或恢复协议，**CL-05 尚未通过**。该结果也不证明生产租户身份隔离；硬编码测试 token 只供公开音频样本使用。模型 `final` 仍仅指输入关闭后服务发出的结果，不证明自动端点检测。Windows/macOS 原生双路与真实云服务均未验证，AD-VI-04 继续 Proposed。
