# CU-S7 固定来源只读门禁

阶段 0 使用 [source-manifest.json](source-manifest.json)固定 `agent-desktop@8ffecc1d3d088727f8d84baf4dde0224aab2e8ad` 的 Git tree、上游 Cargo.lock 与继承样本哈希；当前未修改上游、无机制补丁。来源可放在任意独立绝对路径，不写入 CU-S4/S5 的源码目录。

运行 `python3 spikes/agent-desktop-trusted-delivery/source_gate.py /absolute/path/to/fixed-checkout`。`--check` 在原生派发未获准时返回 2。探针只枚举已知 ref、自动等待、Windows/macOS 物理输入终端，`inspection_scope=known_call_sites_only`，不能当成完整调用图或交付安全证明。输出中的交付与来源两道门槛固定为未证明；新机制须另有补丁、双平台原生证据与 ADR 修订，不能通过改探针布尔值开放派发。

`probe-windows-focus-delivery.ps1` 只在自己创建的两个无敏感输入框之间切换焦点，确认自建窗口仍在前台后发送一个固定 `X` 字符的 Unicode `SendInput` 事件。输出仅含状态与字符计数，不含正文；任何前台检查失败均不注入。它验证 OS 物理输入是否受先前焦点检查绑定，不是 agent-desktop 动作或产品准入证明。

`probe-windows-retained-invoke.ps1` 尝试在独立进程自建 WinForms 按钮上取得并保留 UIA Invoke Pattern，随后才允许做同窗替换诊断。当前系统的 .NET UIA 将该按钮识别为 `Pane` 且不提供 Invoke Pattern，脚本在任何副作用前返回 `probe_ready=false`；见 [证据](../../docs/specs/epic-CU/story-CU-S7/evidence/windows-retained-invoke-unavailable-2026-11-17.md)。这个结果仅说明此探针/fixture 组合不可用，不能判定 agent-desktop 的 Rust UIA 行为。

Windows Rust 原生样本使用 [native-probe](native-probe/)；先以 `git archive` 将固定上游源码复制到忽略目录 `target/upstream`，再运行 `cargo.exe test --offline --locked --manifest-path D:\workspace\yonder\spikes\agent-desktop-trusted-delivery\native-probe\Cargo.toml --test windows_retained_action -- --nocapture`。独立 Cargo.lock、工具链版本、二进制和 fixture 哈希在 manifest 及 [证据](../../docs/specs/epic-CU/story-CU-S7/evidence/windows-retained-action-2026-11-17.md)中。测试仅证明一项自建按钮的保留 NativeHandle 动作安全失败；当前上层 ref 重解析仍可替换目标，`native_dispatch_admitted` 保持 false。
