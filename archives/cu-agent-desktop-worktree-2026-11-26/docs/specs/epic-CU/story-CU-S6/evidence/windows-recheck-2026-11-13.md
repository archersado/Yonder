# Windows 准入复核（2026-11-13）

在同一 Windows 主机上重跑既有隔离诊断，均未接入产品 `ComputerUsePort` 或派发 CUA 动作。

| 样本 | 原生结果 | 边界 |
|---|---|---|
| `probe-lifecycle.ps1` | `fixture_ready=true`、目标与诱饵初次匹配、`replacement_same_hwnd=false`、旧目标不在 SDK 列表、旧目标只读状态调用被拒绝、替代目标匹配、诱饵未变 | 本次仍未发生完整 HWND 复用；`window_generation_proven=false` |
| `probe-other-process-injection.ps1` | 独立进程 F24 抬键发送成功，`unknown_injected_events_observed=1`、`user_events_observed=14` | 同时存在 14 个未标记注入事件，不能逐一归属；`driver_attribution_proven=false` |
| `native-input-observer-probe.exe 500 --detach-observer` | `hooks_detached_for_diagnostic=true`、独立注入成功、`detached_injection_observed=false`，但 `diagnostic_thread_running_after=true` | 再次证明仅检查线程存活会漏掉观察器失效；`hook_health_proven=false` |

以上样本均报告 `admission_ready=false`。本次先有两次 WSL→Windows PowerShell 互操作超时；随后同一命令可运行成功。失败的启动尝试不计为探针执行证据。未新增真实 Yonder 前台、当前 Worker 输入、桌面切换或 macOS 原生样本；AD-CU-09 仍为 Proposed，Windows 产品 CUA 继续关闭。
