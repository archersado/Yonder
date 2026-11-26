# VI-S2 公开音频 WSS 服务进程重启样本

日期：2026-11-23。环境：WSL/Linux，本机回环 TLS WebSocket 测试服务；输入为模型包公开 WAV，未使用用户录音，也未接 Yonder 产品 Connector 或真实云网络。

## 运行

```bash
uv run --with websockets==15.0.1 python spikes/meeting-cloud-audio/wss-public-process-restart-probe.py spikes/meeting-listen/target/asr/sherpa-onnx-streaming-zipformer-zh-14M-2023-02-23/test_wavs/0.wav
```

探针 SHA-256：`2f999c72624215182daa243ccd5c05d696b2986272787c3ac15bca0d8e76cf1e`。公开 WAV SHA-256：`668bf8df51a10027b84d5d8816a1ce11ae93545538dc05cfe2aa6811d399c250`。

```json
{"admission_ready":false,"asr_stream_restored":false,"blind_replay_after_crash":false,"metadata_rows":2,"metadata_schema_audio_free":true,"new_segment_started_after_gap":true,"platform":"linux","precrash_frame_confirmed":true,"process_killed":true,"public_audio_only":true,"restart_reported_lost_with_next_sequence":true,"schema_version":"yonder-public-wss-process-restart-probe/v1","wss_loopback_tls":true}
```

测试服务在确认公开音频第 0 帧后被操作系统终止，再由新进程读取 SQLite 序列元数据。旧会话返回 `lost` 和 `next_sequence=1`；客户端不对旧会话盲目补传，改建新片段从序列 0 发送下一帧。SQLite 表只有会话 ID、下一个序列和状态，不保存音频或正文；临时数据库和证书在退出时删除。

本样本只验证进程重启后的序列元数据可读和安全降级。它没有恢复 ASR 模型流，也没有证明云端持久化、确认与推理之间的原子性、跨实例路由或真实断网恢复。CL-05 仍只部分覆盖；AD-VI-04 保持 Proposed，独立 Verification Goal 未通过。
