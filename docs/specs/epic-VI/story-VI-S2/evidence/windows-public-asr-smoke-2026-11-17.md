# VI-S2 Windows 公开中文音频 ASR 候选样本（2026-11-17）

## 来源与方法

使用官方 [`sherpa-onnx v2.0.1` Windows x64 预编译库](https://k2-fsa.github.io/sherpa/onnx/install/windows/generated/download/windows_x64.html)的 MD/Release/no-TTS 资产与官方 [Zipformer 中文 14M 流式模型](https://k2-fsa.github.io/sherpa/onnx/pretrained_models/online-transducer/zipformer-transducer-models.html)。运行库归档 SHA-256 `11fd6a50b97eed38b54fb16d8219f49b16aa7f6a8e43a042316469ef47652e82` 与发布方 `checksum.txt` 一致；模型归档 SHA-256 `2cbd71b640d9c37d3784f29367333a4577b0398b62e9deeed418170b081cba8b` 为本机计算值。模型包 README 声明 `apache-2.0`；产品许可仍需独立复核。详细文件哈希见 [候选清单](../../../../../spikes/meeting-listen/asr-manifest.json)。运行库、模型和 WAV 只在 Git 忽略的 `target/asr`，未写入产品制品。

[探针](../../../../../spikes/meeting-listen/public-asr-smoke.py) SHA-256 `97570316cb2cc7ff8a1dc132570b5a9f38fe51ec4ddd52deaea02d86f0500118`。它校验两份归档后，在 Windows 原生 `sherpa-onnx.exe` 上依次识别模型包自带的 `0.wav`、`1.wav`；只输出退出码、耗时、汉字数、结果哈希和 `is_final`，不打印或保存识别正文。没有打开本机麦克风或系统声音，也没有使用用户录音。

## 结果

`python3 spikes/meeting-listen/public-asr-smoke.py` 退出码 0：

```json
{"schema_version":"yonder-meeting-audio-public-asr-smoke/v1","platform":"windows","runtime_version":"sherpa-onnx 2.0.1","public_audio_only":true,"transcript_saved":false,"samples":[{"sample_id":"0","exit_code":0,"duration_ms":1406,"wav_sha256":"668bf8df51a10027b84d5d8816a1ce11ae93545538dc05cfe2aa6811d399c250","transcript_character_count":25,"chinese_character_count":25,"transcript_sha256":"e278f706a020286848176f4963f665f0b528db3a4f2625ecf72ad301e71aef3f","is_final":false,"recognition_nonempty_chinese":true},{"sample_id":"1","exit_code":0,"duration_ms":904,"wav_sha256":"30edbabea84ca4c076f5b43bb44495f436f6711319c32a200d3fc5c67c1fee1d","transcript_character_count":23,"chinese_character_count":23,"transcript_sha256":"4410ae0f81a52460154302147c1ca249397499989b81f501eed2d2db46a0f5b4","is_final":false,"recognition_nonempty_chinese":true}],"admission_ready":false}
```

首次探针只检查了 `stdout`，错误地记为“没有汉字”并退出 2；检查输出结构后确认该官方 CLI 把识别结果放在 `stderr` 的 JSON 行。修正为仅解析 JSON 的 `text` 字段，正文仍只在进程内短暂存在；上述为修正后的有效结果，不把首次错误当模型失败。

## 裁决

该固定候选在 Windows 对两个**公开文件**产生非空中文文本，证明离线文件解码的最小可用性。结果 `is_final=false`，所以不声称已经证明最终结果语义；两个 WAV 顺序运行，也不证明双路在线并发、部分结果、端点切换、内存/延迟门槛或 WASAPI 接线。Windows `Windows.Media.SpeechRecognition` 旧候选失败记录仍独立保留。AD-VI-03 为 Proposed，VI-S2 不 ready。
