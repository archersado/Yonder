# CU-S5 原工作区来源门禁复核（2026-11-16）

在现有 Windows/WSL 工作区运行 `python3 spikes/agent-desktop-driver-v2/source_gate.py --check`。扫描约四分半仍无输出；系统进程状态为 `D`（等待磁盘 I/O），CPU 约 1.5%。为避免继续占用工作区，发送 `SIGTERM`；命令以 143 退出，没有形成来源门禁 JSON。

此结果只证明本次原工作区扫描未完成，不能证明是哪一个文件或进程造成阻塞，也不能作为补丁正确或错误的证据。2026-11-13 临时 Linux 目录曾重现固定上游与补丁哈希，但不能替代原 D: 工作区的完整性核对。CU-S5 既有 Rejected 结论不变，原目录不得用于原生动作或产品接线。

随后从同一固定 Git revision 在自动清理的 Linux 临时目录重新克隆、应用唯一声明补丁并运行现有 `source_gate.run()`。来源 revision 为 `d3dc190afbf34cd2377252398ddd5c30efbd093a`，源码树 SHA-256 为 `78f37b45808177601ea6f5b3af1fcd9095ead4ecb9dcd405c3b7abe0e20f9872`，补丁集 SHA-256 为 `39cce93149b7d6267f3acf3b30819f138ca15d0d0a5581c16e3ec36761b11ec4`，均与冻结 manifest 一致。临时目录在命令结束后自动清理。

这次门禁明确返回 `identity_gate_passed=false`、`input_gate_passed=false`、`native_dispatch_admitted=false`。只读源码检查仍观察到动作时从 RefStore 重载/重新解析、自动等待重试、交付后丢弃 landing handle；Windows 鼠标/键盘/shell 三处发送未带可信 attempt 归属，macOS 鼠标/键盘未带 attempt 标记。`synthesis_seams_match_reviewed_inventory=true` 只表示本次已知发送入口与审计清单相符，不是完整调用图或产品安全证明。该结果证明固定源码可复现且核心缺口仍在，**不修复原 D: 目录的磁盘 I/O 问题**，也不改变 Rejected 结论。
