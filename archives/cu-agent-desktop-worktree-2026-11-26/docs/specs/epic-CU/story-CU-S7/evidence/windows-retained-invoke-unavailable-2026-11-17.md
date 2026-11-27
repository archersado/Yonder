# Windows WinForms UIA 保留对象探针不可用（2026-11-17）

尝试用 [`probe-windows-retained-invoke.ps1`](../../../../../spikes/agent-desktop-trusted-delivery/probe-windows-retained-invoke.ps1)（SHA-256 `989126adaebba4190db3b892f92861f3478e9ada70839ed1430368ff909d8542`）在独立 PowerShell 进程创建自有 WinForms 按钮，取得旧控件的 .NET UIA `InvokePattern`，再在同窗替换后尝试调用旧 Pattern。脚本在取得 Pattern 前不执行任何动作；目标仅为自建 fixture。

使用 `powershell.exe -Mta -NoProfile -ExecutionPolicy Bypass -File D:\workspace\yonder\spikes\agent-desktop-trusted-delivery\probe-windows-retained-invoke.ps1`，退出码 1：

```json
{"schema_version":"yonder-windows-retained-invoke-diagnostic/v1","platform":"windows","probe_ready":false,"stage":"read_old_pattern","descendant_count":1,"button_count":1,"old_control_type":"ControlType.Pane","old_class_name":"WindowsForms10.BUTTON.app.0.3c8ea1d_r8_ad1","reason":"InvalidOperationException","admission_ready":false}
```

Win32 子窗口确为 WinForms `BUTTON` 类，但此处 .NET UIA 把它识别成 `Pane`，没有返回可用的 `InvokePattern`。脚本没有进入替换或调用阶段，不能据此证明保留对象安全，也不能据此推断固定上游的 Rust `uiautomation` API 是否可取得 Pattern。后续须用固定上游 Rust API 与支持 Invoke 的自建 native 控件补齐该样本；当前交付门槛仍未通过。
