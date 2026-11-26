# 公开音频 WSS 回执丢失与会话丢失样本（2026-11-23）

## 方法

在 WSL/Linux 本机回环 TLS 测试服务中，只发送固定模型包公开 WAV 的前两帧。第一次连接注入“首帧已接收、确认前关闭”；重连先查询同一会话的已接收序列，再测试重复帧幂等与第二帧。另一路在首帧确认后模拟服务端丢失内存会话，再请求恢复。未采集用户声音，不保存原始音频或转写正文，不连接 ASR、产品 Gateway 或真实云端。

依赖 `websockets==15.0.1`；输入 WAV 哈希见 [此前样本](wsl-public-wss-media-2026-11-18.md)。探针源码 SHA-256：`92133ac34960d60222eebea72a5970ce8c599c518b61aac2667a7b1ac24cdb0c`。命令 `uv run --with websockets==15.0.1 python spikes/meeting-cloud-audio/wss-public-resume-probe.py <公开0.wav>` 退出 0。

```json
{"ack_loss_injected":true,"ack_loss_reconciled":true,"admission_ready":false,"blind_replay_after_loss":false,"duplicate_idempotent":true,"durable_recovery_proven":false,"lost_session_reported":true,"platform":"linux","public_audio_only":true,"raw_audio_saved":false,"schema_version":"yonder-public-wss-resume-probe/v1","second_frame_received":true,"wss_loopback_tls":true}
```

## 解释

本机单进程状态可区分“回执未知但已接收”和“服务端会话丢失”，避免重复推理或盲目补传。该服务仅在内存中保存序列与哈希；真正的进程崩溃、负载均衡节点切换、模型流状态重建、持久确认元数据和公网上的断线时延均未验证。服务端会话丢失时只能标记时间线缺口并由新的会话段继续，不能伪称无损恢复。CL-05 得到部分机制证据，仍未 PASS；AD-VI-04 保持 Proposed。
