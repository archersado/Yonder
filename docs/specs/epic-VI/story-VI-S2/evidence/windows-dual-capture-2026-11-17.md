# VI-S2 Windows 显式双路采集与停止样本（2026-11-17）

## 授权、方法与范围

用户明确要求在 PowerShell 执行已编译的双路探针。本轮命令为：

```powershell
& 'D:\workspace\yonder-vi-s2\spikes\meeting-listen\target\windows-dual-capture-probe.exe' --authorized-start 5000
```

探针 [源码](../../../../../spikes/meeting-listen/windows-dual-capture-probe.cpp) SHA-256 `f047cb03dfb988674b6f37383bc83bb6a20724aa70cfa214c3ea3954bd28b014`，二进制 SHA-256 `40690927610481e15af20359e6d8eab6a3a5acbc2a605ea93031e4cfd7a62482`，构建信息见[零采集预检](windows-endpoint-preflight-2026-11-17.md)。它仅在显式 `--authorized-start` 下使用共享模式 WASAPI：默认输出端点 loopback 与默认麦克风 capture 同时启动，按 10 ms 间隔读取两个 `IAudioCaptureClient` 的包统计。PCM 指针不解引用、不复制、不保存；只输出帧数、包数、静音标志计数和 HRESULT。无参数入口已另行证明零采集。

## 原生结果

PowerShell 退出码 0：

```json
{"schema_version":"yonder-meeting-audio-windows-dual-capture/v1","platform":"windows","authorized_start":true,"duration_ms":5000,"capture_started":true,"pcm_saved":false,"transcript_saved":false,"system_stream_opened":true,"mic_stream_opened":true,"system_stopped":true,"mic_stopped":true,"system_packets":499,"mic_packets":498,"system_frames":239520,"mic_frames":239040,"system_silent_packets":0,"mic_silent_packets":0,"setup_hresult":"0x00000000","system_hresult":"0x00000000","mic_hresult":"0x00000000","admission_ready":false}
```

两路均成功打开、启动并调用 `Stop` 成功，5 秒内分别取到 499/498 包、239520/239040 帧。三个 HRESULT 均为 `0x00000000`。进程正常退出；探针本身没有保存音频或文字。

## 裁决与剩余门禁

这关闭 **Windows 当前默认设备、单次 5 秒显式双路启动与停止** 的受控机制子范围。帧数不能证明录到了可辨声音，`system_silent_packets=0` 不能证明内容与麦克风隔离；本探针不检查 PCM，不能区分回声、其他应用或会议对方。未验证单路暂停/恢复、设备切换、权限撤销、蓝牙、会议应用、故障清理、进程崩溃、ASR 中文部分/最终、时间线、导出与 Agent 请求。macOS 本机无环境。AD-VI-03 仍为 Proposed，VI-S2 和产品听记均不 ready，`admission_ready=false` 正确。
