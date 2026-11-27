# Windows 取消与故障边界契约复核（2026-11-16）

## 范围

在 Windows PowerShell 5.1 会话 1 中运行隔离 Spike 的 [`harness.rs`](../../../../../spikes/agent-desktop-driver/src/bin/harness.rs) 与 [`worker.rs`](../../../../../spikes/agent-desktop-driver/src/bin/worker.rs)。`harness` 始终以 `--mock` 启动 Worker，使用固定无敏感 fixture 状态和 Job Object；没有连接 Agent Gateway、真实应用或原生 CUA 派发。观察与契约结果不能替代 `CANCEL-01/02`、`FAULT-01` 固定动作样本。

## 构建与执行

```powershell
cargo.exe build --manifest-path D:\workspace\yonder\spikes\agent-desktop-driver\Cargo.toml --bin harness --bin worker --locked --offline
D:\workspace\yonder\spikes\agent-desktop-driver\target\debug\harness.exe D:\workspace\yonder\spikes\agent-desktop-driver\target\debug\worker.exe
```

两条命令退出码均为 0。制品 SHA-256：`harness.exe` 为 `5644be3917ad1cad46415dfd2d772fbc5fb5fcf83756835f836003b8086bf0ea`，`worker.exe` 为 `90069a142185caef4c46e520834fba95b09952fe294085d1a2b88c6818a933f0`。源码 SHA-256 分别为 `bc25264e18315732e71da76be5f77ad4be71f735da84cb3525a370f3b6ccfd84`、`b421ff8d6e4edf53212025a22e4a766275d207d2d74abc546df1449d5075804f`。隔离上游固定 revision 的来源门禁另见 [CU-S5 来源复核](../../story-CU-S5/evidence/v2-source-gate-recheck-2026-11-16.md)；本次构建成功本身不验证补丁树哈希。

原生输出：

```json
{"handshake":true,"contract_only_observe_protocol":true,"real_action_evidence":false,"pre_cancel":true,"post_flush_kill":true,"blocking_io_deadline_kill":true,"deadline":true,"malformed_worker":true,"quarantine":true,"missed_cleanup_quarantine":true,"native_evidence":false}
```

## 判定

`harness` 代码对每项为 true 的字段均有拒绝分支：flush 前取消返回 `NotDispatched`；flush 后取消、阻塞响应超时和畸形响应按保守边界进入 `Unknown`；清理无法证明时共享宿主隔离状态阻止新 Supervisor 绕过。该结果支持 **Windows mock Worker 的取消/故障协议前置检查**。

本次没有在真实动作 flush 后制造崩溃，也没有验证副作用零重试和完整清理。特别是 [Windows 清理前置验证](windows-containment-preflight-2026-11-16.md)仍返回 `Unproven`，所以不能把 `post_flush_kill=true` 解释为 `CANCEL-02` 通过。没有 macOS 同语义样本。`CANCEL-01/02` 与 `FAULT-01` 的完整固定样本均未通过，agent-desktop 原生派发维持关闭。
