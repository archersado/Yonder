# CU-S5 v2 来源与动作门禁复核（2026-11-09）

性质：阶段 0 只读复核；没有执行原生 CUA 动作，不构成独立 Verification Goal。

## 来源

- Yonder 检查基线：`0c1ef7ec3687d1267ded5b62d676f4d1f9bc8be6`。
- 固定上游 revision：`d3dc190afbf34cd2377252398ddd5c30efbd093a`。
- v2 独立源码树 SHA-256：`78f37b45808177601ea6f5b3af1fcd9095ead4ecb9dcd405c3b7abe0e20f9872`；补丁集 SHA-256：`39cce93149b7d6267f3acf3b30819f138ca15d0d0a5581c16e3ec36761b11ec4`。当前补丁集只有 v1 hit-test 修复，没有 v2 身份或输入补丁。
- 命令：`python3 spikes/agent-desktop-driver-v2/source_gate.py`；退出码 0，结果中的 `identity_gate_passed=false`、`input_gate_passed=false`、`native_dispatch_admitted=false`。

同日再次运行该命令：固定上游 revision、源码树 SHA-256 与补丁集 SHA-256 均未变化，三个门禁字段仍为 `false`。退出码 0 只表示来源探针执行成功，不表示候选 Driver 准入通过。

## 本次新增的只读检查

`source_gate.py` 除原有已知路径外，现检查：快照只持久化 `RefMap`；`NativeHandle` 为线程绑定且不可跨线程传递；Windows 同时存在语义点击与物理点击终端；macOS 存在物理键盘终端。上述检查在固定源码上均为 `true`。它们解释了为何仅在派发前重新验证一个引用或给少数 `SendInput` 调用加标记，不能证明 V2-02/V2-03。

探针仍声明 `inspection_scope=known_seams_only`，没有覆盖所有动作终端、提供保留对象的 v2 补丁、证明 UIA/AX provider 在最终交付点不转发、或完成用户/其他注入/当前 Worker 输入的双平台归属实验。Windows 同标记独立进程诊断已证明标记可碰撞，见[既有证据](windows-raw-input-forged-tag-2026-11-06.md)。

## 准入结论

CU-S5 仍处于阶段 0，V2-02/V2-03 未通过。按 AD-CU-08，不运行隔离 fixture 原生动作，也不把 v2 接入 Windows 产品 Gateway。需要先完成候选补丁和双平台机制证据，再由独立 Verification Goal 复核；截至 2026-11-11 仍无可行机制时按既定 ADR 门槛收为 Rejected。

Windows 产品 `TaskHost::query_session` 当前仍传入 `computer=None`、`targets=None`。Windows 产品 CUA 的后续接线需独立产品 Story 与 OpenSpec，并先解决 Windows 可信目标解析、用户输入抢占、受监管 Worker 和打包分发验证；本次只读复核不授权接线。

补充 Windows 原生受控搜索见 [CU-S6 HWND 样本](../../story-CU-S6/evidence/windows-hwnd-reuse-search-2026-11-09.json)：512 次窗口替换没有完整 HWND 复用，`window_generation_proven=false`；上限 70,000 次的精确搜索因运行时间过长中止，不能据此声称 V2-02 已验证。
