# Windows 物理输入最终目标约束诊断（2026-11-17）

## 目的与方法

在 Windows PowerShell STA 会话运行 [`probe-windows-focus-delivery.ps1`](../../../../../spikes/agent-desktop-trusted-delivery/probe-windows-focus-delivery.ps1)，SHA-256 `631acdcbfa07af4ccce7c59e6dc617f20a0d2115e438bd5361f5e7de29428175`。脚本只创建一个自有 WinForms 窗口及目标/诱饵两个空输入框。确认自建窗口前台、目标获得焦点后，在发送前将焦点转到同窗诱饵，再以 Windows `SendInput` 发送固定无敏感字符 `X` 的 Unicode key-down/up。只输出状态、事件数与两个输入框的字符计数；结束即关闭窗口，不记录正文，也不向真实应用发送输入。

该试验有意改变检查与交付之间的焦点，用来证伪“动作前确认目标焦点即可保证物理键盘最终交付同一元素”的假设。它不是 agent-desktop Worker 的真实动作测试，不满足 S7-DELIVERY-02 正式样本。

## 原生结果

有效运行退出码 0：

```json
{"schema_version":"yonder-windows-focus-delivery-diagnostic/v1","platform":"windows","fixture_foreground":true,"preflight_target_focused":true,"focus_changed_before_send":true,"fixture_foreground_at_send":true,"send_input_events":2,"input_struct_size":40,"send_input_error":0,"target_character_count":0,"decoy_character_count":1,"unbound_delivery_to_decoy":true,"admission_ready":false}
```

此前两次准备运行均未作为有效样本：首次 P/Invoke `INPUT` 结构只有 32 字节，`SendInput` 返回 0、错误 87；修正为 40 字节后，自建窗口未取得前台，脚本按门禁零发送。最终样本修正了结构尺寸并确认自建窗口前台。

## 判定与边界

有效样本表明：**Windows 物理键盘输入没有继承先前的目标焦点检查**，输入实际进入发送时获得焦点的同窗诱饵。与 [Microsoft `SendInput` 文档](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-sendinput)一致：该 API 把事件插入键鼠输入流，参数没有 HWND 或 UIA 元素。由此否定仅靠前置焦点检查加 `SendInput` 的候选机制；它也说明 Yonder 自有输入 Broker 或虚拟 HID 若仍只向全局键盘流发事件，不能单独解决**目标元素**绑定问题。这是从接口和受控样本作出的推论，不声称已验证所有未来 OS Driver 设计。

本试验未覆盖真实用户并发、WPS/Office/Notepad、macOS、agent-desktop 自身 patch、输入来源认证或全量 15 样本。AD-CU-10 仍为 Proposed；新候选若无法提供不同于焦点预检的可验证最终交付机制，按期限和淘汰规则 Rejected。原生派发继续关闭。
