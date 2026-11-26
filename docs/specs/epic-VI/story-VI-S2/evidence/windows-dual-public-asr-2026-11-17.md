# Windows 公开 WAV 双在线流识别隔离证据（2026-11-17）

## 范围与方法

在 Windows 本机使用官方 `sherpa-onnx v2.0.1` C API 和固定中文流式 Zipformer 14M 模型。一个识别器创建两条在线流，将模型包内 `test_wavs/0.wav` 与 `1.wav` 分别按 1600 帧交错送入；再以相同分块方式各自单独识别，比较两路完整结果。未采集用户声音，不打印或保存转写正文。归档与探针哈希见 [`asr-manifest.json`](../../../../../spikes/meeting-listen/asr-manifest.json)。

## 结果

编译退出 0，探针退出 0，标准错误 0 字节。结构化结果：

```json
{"schema_version":"yonder-meeting-audio-windows-dual-public-asr/v1","platform":"windows","public_audio_only":true,"transcript_saved":false,"streams_created":true,"both_input_finished":true,"lane0_sample_count":89784,"lane1_sample_count":82449,"lane0_decode_steps":17,"lane1_decode_steps":15,"lane0_partial_updates":11,"lane1_partial_updates":12,"lane0_text_bytes":75,"lane1_text_bytes":75,"lane0_text_sha256":"e278f706a020286848176f4963f665f0b528db3a4f2625ecf72ad301e71aef3f","lane1_text_sha256":"46ff345f382ded75fd7a856ad8e97db0004ace68e8d5225797d2ebd1740b6d3f","matches_sequential_baseline":true,"both_nonempty":true,"different_results":true,"admission_ready":false}
```

第一次将双流结果直接与官方命令行单文件运行对比时，第二路哈希不同；命令行的送帧方式与探针不同，不能用它证明串流。改为同一 C API、同一分块的单路对照后，两路各自一致。该结果只支持公开样本的识别流隔离和部分更新；仍需验证 WASAPI 实时接线、来源标注、最终片段语义、暂停恢复、故障释放和有界资源。`admission_ready=false`，VI-S2 尚不可宣称 ready。
