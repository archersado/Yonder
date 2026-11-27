# agent-desktop 上游后续提交缺口复核（2026-11-16）

范围：只读检查公开仓库 `vercel-labs/agent-desktop`。GitHub compare 显示 `main` 相对 CU-S5 冻结 revision `d3dc190afbf34cd2377252398ddd5c30efbd093a` 前进 25 个提交；`git ls-remote` 独立确认本次 `main` 指向 [`8ffecc1d3d088727f8d84baf4dde0224aab2e8ad`](https://github.com/vercel-labs/agent-desktop/commit/8ffecc1d3d088727f8d84baf4dde0224aab2e8ad)。本次固定该 SHA 的文件内容，逐一检查已知门禁调用点。compare 的文件列表只返回前 300 项，因此不把未列出的文件解释为没有变化。没有克隆或执行上游代码。

## 已核对的调用点

| 门禁 | 固定提交的上游文件 | 观察 |
|---|---|---|
| 动作保留对象 | [`commands/helpers.rs`](https://github.com/vercel-labs/agent-desktop/blob/8ffecc1d3d088727f8d84baf4dde0224aab2e8ad/crates/core/src/commands/helpers.rs)、[`ref_action/ref_action_single.rs`](https://github.com/vercel-labs/agent-desktop/blob/8ffecc1d3d088727f8d84baf4dde0224aab2e8ad/crates/core/src/ref_action/ref_action_single.rs)、[`ref_action/ref_action_wait.rs`](https://github.com/vercel-labs/agent-desktop/blob/8ffecc1d3d088727f8d84baf4dde0224aab2e8ad/crates/core/src/ref_action/ref_action_wait.rs) | 已知路径仍调用 `resolve_saved_ref`，动作仍经 `execute_with_auto_wait_and_lease`，单次 dispatch 仍丢弃 landing handle；`resolves_again` 分支仍在。没有从这些文件取得 snapshot 原生对象一直保留到最终副作用交付点的证明。 |
| Windows 当前 Worker 输入归属 | [`keyboard_send.rs`](https://github.com/vercel-labs/agent-desktop/blob/8ffecc1d3d088727f8d84baf4dde0224aab2e8ad/crates/windows/src/input/keyboard/keyboard_send.rs)、[`mouse_send.rs`](https://github.com/vercel-labs/agent-desktop/blob/8ffecc1d3d088727f8d84baf4dde0224aab2e8ad/crates/windows/src/input/mouse/mouse_send.rs)、[`shell_surface_raise.rs`](https://github.com/vercel-labs/agent-desktop/blob/8ffecc1d3d088727f8d84baf4dde0224aab2e8ad/crates/windows/src/system/shell/shell_surface_raise.rs) | 三个已知 `SendInput` 入口仍以 `dwExtraInfo: 0` 构造输入；没有看到 attempt/Worker 绑定。即使日后加相同标记，[既有独立进程伪造样本](windows-raw-input-forged-tag-2026-11-06.md)说明仅靠此值也不能认证来源。 |
| macOS 当前 Worker 输入归属 | [`keyboard_event.rs`](https://github.com/vercel-labs/agent-desktop/blob/8ffecc1d3d088727f8d84baf4dde0224aab2e8ad/crates/macos/src/input/keyboard/keyboard_event.rs)、[`input/mouse/mod.rs`](https://github.com/vercel-labs/agent-desktop/blob/8ffecc1d3d088727f8d84baf4dde0224aab2e8ad/crates/macos/src/input/mouse/mod.rs) | 这些已知入口继续调用 `post_to_pid`/`post(CGEventTapLocation::HID)`，未见给当前 attempt/Worker 设置不可伪造归属；这只是调用点审计，不证明全平台所有入口的缺失。 |
| 固定动作范围 | [`windows/actions/dispatch.rs`](https://github.com/vercel-labs/agent-desktop/blob/8ffecc1d3d088727f8d84baf4dde0224aab2e8ad/crates/windows/src/actions/dispatch.rs) | Windows `TypeText` 与 `PressKey` 仍进入物理键盘路径；因此只保留语义 Click 不能覆盖 CU-S4/CU-S5 的固定样本。 |

结论：**截至所检提交，已知两个阻断门禁没有因上游后续提交自动解除。** 这不是对全部 25 个提交的完整安全审计，也不证明未来版本不可能提供新机制。冻结的 CU-S5 仍按 AD-CU-07/08 Rejected；若要使用新上游版本，必须先重新冻结来源、补丁、依赖与 15 个固定样本，建立实质不同的 ADR/Story/OpenSpec，并取得 Windows/macOS 独立原生证据，不能把当前查询当作新候选准入。
