# Windows Worker 清理前置验证（2026-11-16）

## 目的与边界

复核固定样本 `CANCEL-02` 的 Windows Worker 进程容器前置能力。仅运行 [`windows_containment.rs`](../../../../../spikes/agent-desktop-driver/tests/windows_containment.rs) 中的受控子进程测试：用 Job Object 启动一个等待中的 `cmd.exe` 子进程，终止 Job 并等待子进程。不创建 CUA 任务、不发送桌面动作，也不模拟 flush 后 kill 的完整样本。

## 原生执行

Windows PowerShell 5.1 会话 1，命令：

```powershell
cargo.exe test --manifest-path D:\workspace\yonder\spikes\agent-desktop-driver\Cargo.toml --test windows_containment --locked --offline -- --exact suspended_child_is_job_assigned_then_can_be_terminated_and_waited --nocapture
```

退出码 0；`1 passed; 0 failed`。本轮编译的 `windows_containment-8e03626419dcb5ba.exe` SHA-256 为 `3e902bba500df3fe993d75dfa449b1b42ccddaeb5b370fac01fcd936217cb16f`；测试源码 SHA-256 为 `097d27e09bda13c8300aa9d3c8e77170f7460f2762a5f01ce386c5d8aefbb1a1`。

测试断言 `terminate_and_probe` 返回 `CleanupVerdict::Unproven`。[`WindowsJob`](../../../../../spikes/agent-desktop-driver/src/containment/windows.rs) 用 `CREATE_SUSPENDED` 启动、分配 Job Object 后恢复线程；终止时等待进程并探查进程是否停止。当前清理探针只给出进程树消失条件，桌面句柄、输入钩子、权限和临时状态字段保持缺省，不能得出 `Released`。证据校验器要求 `Unproven` 对应全局 quarantine 与失败，且 `CANCEL-02` 的通过条件要求 `Released`。

## 判定

**Job Object 启动与终止的单项原生测试通过；`CANCEL-02` 未通过。** 这次没有执行 flush 前后时序、任务 `unknown`、零重试或独立只读清理，也没有 Windows/macOS 双平台结果。当前 agent-desktop 候选仍按 [AD-CU-07](../../../../../_bmad-output/planning-artifacts/architecture/architecture-Yonder-2026-09-09/AD-CU-07-AGENT-DESKTOP-DRIVER-SPIKE.md) Rejected，不能以子进程测试代替固定动作样本或产品准入。
