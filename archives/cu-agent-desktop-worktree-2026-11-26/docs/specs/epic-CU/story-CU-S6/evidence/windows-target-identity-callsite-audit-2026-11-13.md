# Windows 目标身份调用点审计（2026-11-13）

范围：仓库当前 `crates/adapters/src/cua_worker.mjs`、锁定的 `@trycua/cua-driver@0.25.0` 在 Windows 原生环境返回的工具输入 schema，以及微软公开 Win32/UI Automation 契约。没有对 SDK 原生 DLL 做完整调用链证明，也没有派发 CUA 动作。

## 可确认事实

- 产品 Worker 先调用 `get_window_state(pid, window_id)`，之后另一次调用动作工具；仅当动作 schema 有 `pid`/`window_id` 字段且 `scope` 不为 `desktop` 时才附上目标。`type_text` 在特定分支可从观察结果附上 `element_token`。这些步骤见 `crates/adapters/src/cua_worker.mjs` 第 33–54 行；前后还有独立的 Observe，不能把 Observe 当作交付点原子约束。
- [锁定 SDK 的 Windows 工具输入字段原生清单](windows-sdk-target-binding-inventory-2026-11-13.json)显示 `click`、`double_click`、`press_key`、`type_text`、`bring_to_front` 均接受 PID 与 window ID；部分接受 element token 或 desktop scope。`launch_app` 不接受这些字段，符合其创建应用的工具性质。输入 schema 只能证明参数形式，不能证明 SDK 在最终副作用交付点如何使用参数。
- [Microsoft `IsWindow` 说明](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-iswindow)明确警告：检查非本线程创建的窗口后，该窗口仍可销毁，句柄也可能复用并指向另一窗口。因此宿主在动作前单独检查 HWND 不是对象生命周期锁。
- [Microsoft `GetRuntimeId` 说明](https://learn.microsoft.com/en-us/windows/win32/api/uiautomationclient/nf-uiautomationclient-iuiautomationelement-getruntimeid)说明 UIA RuntimeId 也可能随时间复用；[CompareElements](https://learn.microsoft.com/en-us/windows/win32/api/uiautomationclient/nf-uiautomationclient-iuiautomation-compareelements)可比较两个 UIA 元素，但当前 Worker 没有把保留的 UIA 元素对象交给 SDK 动作调用。

## 准入判断

现有源码与输入 schema **未提供可复核的窗口对象代际或“观察对象与实际动作交付对象相同”证明**。这不是 SDK 已发生误投递的证据；它说明目前不能凭 PID/HWND、一次 `get_window_state`、动作后的 Observe 或 RuntimeId 字符串将 WIN-CUA-01 判通过。要改判需在固定 SDK/补丁下证明最终交付点的身份约束，并覆盖受控窗口销毁重建和完整 HWND 复用；任何真实动作验证仍受 AD-CU-09 的 Spike 门禁约束。Windows 产品 `ComputerUsePort` 继续关闭。
