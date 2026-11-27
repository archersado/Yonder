# Yonder 前台样本准备（2026-11-13）

复测前，当前 Windows 会话中无运行中的 `yonder-desktop`/`Yonda` 进程；因此先前在本会话里持续采到外部窗口，不能验证自身应用排除。

启动现有 `target/debug/yonder-desktop.exe` 调试构建后，进程状态为 `started=true`、`responding=true`、`main_window_present=true`。随后运行 `probe-foreground.ps1 -VerifySdk -StartDelaySeconds 2`：`yonder_foreground_seen_during_delay=false`、`own_application_excluded=false`、`target_candidate=true`、`sdk_read_status=matched`。这说明后台启动虽创建了小龙窗口，本次采样期间它仍未成为前台；不计作 `reason=own_application` 原生拒绝样本。没有派发 CUA 动作。

已向用户请求通过系统托盘“显示小龙”手动激活并回传延时采样结果；本项在拿到实际前台样本前保持待验证。
