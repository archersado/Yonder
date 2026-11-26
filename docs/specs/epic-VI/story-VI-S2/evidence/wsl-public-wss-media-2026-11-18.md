# 公开双路 WAV 本机 WSS 传输样本（2026-11-18）

## 环境与输入

在 WSL/Linux 使用 Python、`websockets==15.0.1` 和临时自签证书，服务只监听 `127.0.0.1`；客户端通过该证书建立 `wss://localhost` 信任。没有连接 Yonder Gateway、真实云服务或 ASR，没有采集用户声音。测试源为官方中文 Zipformer 14M 模型包的 `test_wavs/0.wav`、`1.wav`；归档哈希见 [`asr-manifest.json`](../../../../../spikes/meeting-listen/asr-manifest.json)。

- 输入 WAV SHA-256：`668bf8df51a10027b84d5d8816a1ce11ae93545538dc05cfe2aa6811d399c250`、`30edbabea84ca4c076f5b43bb44495f436f6711319c32a200d3fc5c67c1fee1d`。
- 探针源码 SHA-256：`ed05bad39de642ee23f3aedf50896612308a9bc25da465c4c3d4683e6a184130`。
- 命令：`uv run --with websockets==15.0.1 python spikes/meeting-cloud-audio/wss-public-media-probe.py <公开0.wav> <公开1.wav>`；退出码 0。

```json
{"admission_ready":false,"asr_connected":false,"lane_frame_counts":[57,52],"loopback_tls":true,"max_media_queue":8,"platform":"linux","public_audio_only":true,"queue_limit":8,"schema_version":"yonder-public-media-wss-probe/v1","stop_ack_ms":4.779,"stop_preempted_queued_media":true,"transcript_saved":false,"two_lane_hash_match":true,"unauthorized_rejected":true}
```

## 解释

本次只部分覆盖 CL-01、CL-02 和 CL-04：无效会话被拒绝、两路内容哈希各自一致、测试队列容量固定且停止先于余下媒体发送。4.779 ms 是本机回环的单次样本，不代表公网时延或 SLA。TLS 使用测试证书和硬编码公开样本 token，只为证明机制；生产身份、租户隔离与证书部署尚未验证。测试服务在一个进程中模拟慢处理，不含流式识别，故 CL-03、CL-05～08 及 Windows/macOS 原生 E2E 仍未通过。
