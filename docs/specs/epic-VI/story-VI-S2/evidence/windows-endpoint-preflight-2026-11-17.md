# VI-S2 Windows 零采集端点预检（2026-11-17）

## 范围

在本机 Windows 运行隔离 [端点探针](../../../../../spikes/meeting-listen/windows-endpoint-probe.cpp)。它只调用默认 render/capture endpoint、`IAudioClient` 激活及 `GetMixFormat`，不调用 `Initialize`、`Start` 或 `GetBuffer`。固定源码 SHA-256 `6dcbdcc14ec884dd1948c7e4779ef29ae8e26382b225a7bbb4f0403999d37afb`，二进制 SHA-256 `bf267874c658b4b03c69d186e862f799a6dab07f5cc2b8243db6dd49f861e9e2`。本机 Visual Studio Build Tools MSVC `14.44.35207` 与 Windows SDK `10.0.26100.0` 编译；无音频、正文、设备名或标识落盘。

[双路受控探针](../../../../../spikes/meeting-listen/windows-dual-capture-probe.cpp)源码 SHA-256 `f047cb03dfb988674b6f37383bc83bb6a20724aa70cfa214c3ea3954bd28b014`，二进制 SHA-256 `40690927610481e15af20359e6d8eab6a3a5acbc2a605ea93031e4cfd7a62482`。本轮**只运行无参数默认拒绝路径**，没有运行 `--authorized-start`；超范围时限 `0` 被拒绝并返回退出码 3。[构建脚本](../../../../../spikes/meeting-listen/build-windows.cmd) SHA-256 `2c5ebbf996a7ddb81745e585fa4e0a94d5d8bd32c81599a4f423febeef79fc7c`。

## 结果

端点探针退出码 0：

```json
{"schema_version":"yonder-meeting-audio-windows-endpoint-preflight/v1","platform":"windows","capture_started":false,"pcm_read":false,"audio_saved":false,"render_endpoint_available":true,"render_audio_client_available":true,"render_mix_format_ok":true,"mic_endpoint_available":true,"mic_audio_client_available":true,"mic_mix_format_ok":true,"setup_hresult":"0x00000000","render_hresult":"0x00000000","mic_hresult":"0x00000000","admission_ready":false}
```

双路探针无参数退出码 0：`authorized_start=false`、`capture_started=false`、两路 `stream_opened=false`、包/帧计数均为 0、`admission_ready=false`。无效时限命令退出码 3，输出 `duration must be 1000..10000 ms`，未进入 COM 或音频初始化。

## 判定

仅证明这台 Windows 机器的默认输出和麦克风端点可取得客户端与混音格式；**不证明** WASAPI loopback 初始化、双路真实采集、暂停/恢复、停止释放或中文 ASR。微软的 [WASAPI loopback 说明](https://learn.microsoft.com/en-us/windows/win32/coreaudio/loopback-recording)明确要求共享模式 render endpoint 的 loopback capture stream；本探针还没有启动该流。主动采集样本须由用户本轮手动执行显式入口，输出仍只含计数与错误码。macOS 本机无环境，记 `environment_unavailable`。AD-VI-03 保持 Proposed，VI-S2 不 ready。
