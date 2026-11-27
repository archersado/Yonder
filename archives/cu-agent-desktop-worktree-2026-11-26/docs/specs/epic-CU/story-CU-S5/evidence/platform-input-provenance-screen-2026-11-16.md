# agent-desktop 输入来源接口筛查（2026-11-16）

性质：对 Windows/macOS 官方接口及仓库既有诊断的只读筛查。仅判断是否已出现能重开 Driver 候选的机制；没有运行新的原生动作，也不改变 AD-CU-08 的 Rejected、CU-S5 的 `deferred` 或固定样本。

## Windows：来源类别不等于 Worker 身份

- [Microsoft `INPUT_MESSAGE_ORIGIN_ID`](https://learn.microsoft.com/en-us/windows/win32/api/winuser/ne-winuser-input_message_origin_id)仅给出 `HARDWARE`、`INJECTED`、`SYSTEM` 等类别。文档明确：`HARDWARE` 还可能是带 UIAccess 的应用注入；`INJECTED` 指无 UIAccess 应用经 `SendInput` 注入。它没有提供进程、`attempt_id` 或 `worker_instance_id`。因此以此枚举替代当前 Worker 身份验证，不能排除其他进程输入。
- [Microsoft `KBDLLHOOKSTRUCT`](https://learn.microsoft.com/en-us/windows/win32/api/winuser/ns-winuser-kbdllhookstruct/)提供注入标志和 `dwExtraInfo`，没有可信发送方进程字段。仓库[独立进程同标记诊断](windows-raw-input-forged-tag-2026-11-06.md)已实测另一进程可使用相同标记；用标记或注入类别作认证均不能通过 V2-03。
- [Microsoft `LowLevelKeyboardProc`](https://learn.microsoft.com/en-us/windows/win32/winmsg/lowlevelkeyboardproc)明确说明 Windows 7 及之后，超时钩子会被静默移除，应用无法知道。因此仅靠钩子线程存活不能证明连续观察；仓库已有[Windows 输入钩子诊断](../../story-CU-S4/evidence/windows-input-hook-diagnostic-2026-11-05.md)记录这一门禁缺口。
- [Microsoft Kbfiltr 样例](https://learn.microsoft.com/en-us/samples/microsoft/windows-driver-samples/keyboard-input-wdf-filter-driver-kbfiltr/)过滤键盘设备输入，可以成为**物理输入通道的候选研究对象**。官方样例没有声称能认证 `SendInput` 的发送进程、提供鼠标覆盖、完成 attempt 归属或保证观察器持续健康。把它作为 Yonder 自有签名 Driver 还需要单独的架构决策、部署和双平台机制证明；目前不能据此重开 agent-desktop 原生派发。

## macOS：失效事件只覆盖观察器状态的一部分

[Apple `CGEventType.tapDisabledByTimeout`](https://developer.apple.com/documentation/coregraphics/cgeventtype/tapdisabledbytimeout)提供事件 tap 超时被禁用的信号；这可作为失效冻结的一个输入。现有源码和证据尚未证明全部 HID post、`post_to_pid`、异常释放路径均绑定当前 attempt，也没有证明其他进程输入无法伪装为当前 Worker；因此 V2-03 的 macOS 部分仍未通过。

## 结论与下一步门槛

上述接口没有形成可验证的“三类输入归属 + 连续健康”完整机制。特别是 Windows 消息来源类别、`dwExtraInfo` 和键盘设备过滤分别只解决问题的一部分；把它们并列使用也尚无覆盖所有事件的实证。与[后继路线筛查](successor-route-screen-2026-11-16.md)及[上游后续提交复核](upstream-head-gap-check-2026-11-16.md)合看，当前没有可按原 15 个样本、双平台、最终交付身份和输入归属门槛进入新 Spike 的已验证设计。

如以后提出 Yonder 自有输入控制层，须先定义可以测试的来源认证、失效冻结和动作交付约束，说明 Windows/macOS 两端实现与正式签署/权限要求，再按新 ADR、Story 三份设计、OpenSpec 和有期限的双平台 Spike 推进。不能复用过期的 AD-CU-08 批准，也不能以本次只读筛查作为 Verification Goal PASS。
