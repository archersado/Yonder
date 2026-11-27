# CU-S5 来源门禁复核（2026-11-13）

运行 `python3 spikes/agent-desktop-driver-v2/source_gate.py --check` 时，已准备源码中的上游跟踪文件 `probes/windows/22-capture-clipboard/probe.ps1` 在读取期间报 `PermissionError`；随后 `git status` 显示该文件已删除。只从固定上游 revision 恢复该文件后，文件再次消失，门禁按改动文件集合不符拒绝复用。将源码复制到临时 Linux 目录的尝试又遇到另一上游跟踪文件 `probes/windows/scratch/run-capture-clipboard-dogfood.ps1` 读取失败，随后该文件也显示已删除。

这两处删除的来源尚未确定；没有证据证明是源码变更、Windows 安全软件或其他进程造成。原 Windows 工作区中的已准备目录仍不满足来源门禁，不覆盖其中其余改动。

另从完整的固定上游 Git 来源，在自动清理的临时 Linux 目录重新检出 `d3dc190afbf34cd2377252398ddd5c30efbd093a` 并应用唯一声明补丁。原 `prepare_upstream.py` 与 `source_gate.py` 完整运行，源码树 SHA-256 为 `78f37b45808177601ea6f5b3af1fcd9095ead4ecb9dcd405c3b7abe0e20f9872`，补丁集 SHA-256 为 `39cce93149b7d6267f3acf3b30819f138ca15d0d0a5581c16e3ec36761b11ec4`，均与 `source-manifest.json` 及 2026-11-09 记录相同。这证明固定 revision 与补丁仍可重现，**不证明原 Windows 工作区目录完整**。门禁结果继续为 `inspection_scope=known_seams_only`、`identity_gate_passed=false`、`input_gate_passed=false`、`native_dispatch_admitted=false`；不得接入产品。原目录需查明文件消失原因并恢复完整性后再复用。
