# Windows 双通道输入观察对照复核（2026-11-16）

## 范围

在 Windows 会话 1 中运行既有 [`probe-f24-correlation.ps1`](../../../../../spikes/cua-windows-admission/probe-f24-correlation.ps1)。独立进程只发送一次固定 `F24` 抬键；诊断窗口同时注册低级键盘钩子与 Raw Input。先运行正常对照，再主动卸载钩子运行故障对照。两次命令退出码均为 0。没有记录其他键值、输入正文、设备标识或原始时间戳；没有接入 Yonder CUA 派发。

## 原生结果

正常对照：

```json
{"schema_version":"yonder-windows-f24-correlation-diagnostic/v1","platform":"windows","injection_sent":true,"hook_detach_requested":false,"hook_detached":false,"hook_f24_up_count":1,"raw_f24_up_count":1,"hook_injected_flag":true,"raw_errors":0,"pair_within_250ms":true,"pair_latency_ms":3.2898,"hook_health_proven":false,"source_attribution_proven":false,"admission_ready":false}
```

主动卸载钩子：

```json
{"schema_version":"yonder-windows-f24-correlation-diagnostic/v1","platform":"windows","injection_sent":true,"hook_detach_requested":true,"hook_detached":true,"hook_f24_up_count":0,"raw_f24_up_count":1,"hook_injected_flag":false,"raw_errors":0,"pair_within_250ms":false,"pair_latency_ms":null,"hook_health_proven":false,"source_attribution_proven":false,"admission_ready":false}
```

## 判定

该受控事件在钩子正常时被两通道分别观察；主动卸载钩子后，Raw Input 仍收到事件，钩子没有收到。因此，**此故障样本**存在可检测的跨通道计数差异。这比仅检查观察器消息线程存活更有信息，但一次固定键值事件不足以证明事件级因果配对、所有键鼠与注入 API 的覆盖、实际故障检测延迟、持续钩子健康或当前 Worker 的不可伪造身份。两个输出均明确 `hook_health_proven=false`、`source_attribution_proven=false`、`admission_ready=false`。

本复核不改变 [AD-CU-08](../../../../../_bmad-output/planning-artifacts/architecture/architecture-Yonder-2026-09-09/AD-CU-08-AGENT-DESKTOP-V2-DELIVERY-PROOF.md) 的 Rejected，也不使 V2-03 通过。后继机制如果用双通道保守冻结，仍须先定义事件配对、超时窗口、漏报处理、真实用户与其他注入归属，并完成 Windows/macOS 同语义固定样本。
