# agent-desktop 后继路线筛查（2026-11-16）

性质：Rejected 后的只读源码与固定样本对照，不建立新候选 ADR，不执行原生动作，也不改变 CU-S5 截止规则。

## 固定样本不能被动作范围缩减替代

[CU-S4 固定样本目录](../../../../../openspec/changes/cu-s4-agent-desktop-driver-spike/sample-catalog.md)要求 Windows Notepad/Electron、WPS 与 macOS TextEdit/Electron、Office 的 `ACTION-TYPE-FIXTURE-TEXT-QUALIFIED-REF`；还要求文件资源管理器/Finder 点击，以及真实用户输入抢占、当前 Worker 合成输入归属、取消、故障、显示和分发。CU-S5 的 `sample-definitions-v2.json` 继承全部 15 个必做样本。因此，仅宣布“只支持 UIA/AX 语义 Click”或去掉物理键盘/鼠标不能满足既有验收。

## 当前上游动作终端

- Windows 固定源码 `crates/windows/src/actions/dispatch.rs` 的 `TypeText`、`PressKey` 使用 `physical_keyboard`；`DoubleClick`、`RightClick`、`TripleClick` 使用 `physical_click`；空 NativeHandle 的 `PressKey` 还可进入全局按键路径。Click 虽可走 UIA Invoke/Legacy，不能代替文本输入和所有固定动作。相邻 `physical_keyboard_tests.rs` 及 `input_envelope_parity_tests.rs` 把文本输入/按键结果标为 `SendInput`。
- macOS 固定源码 `crates/macos/src/actions/dispatch.rs` 的 `TypeText`、`PressKey` 经过物理键盘路径；Click 的链式策略还可能进入物理鼠标路径。只靠保留 AX 对象无法证明这些物理输入在最终交付点仍指向同一对象。
- [最新固定来源门禁](v2-source-gate-recheck-2026-11-16.md)仍确认动作时重新解析、自动等待重试和 landing handle 丢弃，以及发送入口缺少可信 attempt 归属。Windows [同标记伪造样本](windows-raw-input-forged-tag-2026-11-06.md)已否定仅靠 `dwExtraInfo` 识别当前 Worker。

## 后继决策门槛

截至本次筛查，**没有发现与原 v2 实质不同且能覆盖固定样本的已验证机制**。这是对当前冻结源码、补丁和证据的结论，不声称所有未来实现都不可能。

如要另立候选，先提出可在 Windows/macOS 最终动作交付点复核同一原生对象的机制，并给出真实用户、其他进程注入和当前 Worker 输入的不可伪造归属及观察器持续健康方案；固定 15 样本、双平台、期限和淘汰门槛不得自动缩减。获得新的 Architecture Decision 与 Story/OpenSpec 后才可实施新 Spike。当前继续维持 AD-CU-07/08 Rejected、CU-S5 `deferred` 和 agent-desktop 原生派发关闭。
