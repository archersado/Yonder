# Windows trycua 产品准入 Spike

`probe-foreground.ps1` 只读采样当前前台窗口两次、可见性、根窗口、物理外框、进程实例可读性，以及当前线程桌面与输入桌面的名称是否一致。它不输出 HWND、PID、标题、桌面名称或路径，不注入输入，不接产品 Gateway。`target_candidate=true` 仅表示本次只读候选满足基础条件；窗口对象代际和用户输入观察尚未证明，因此 `admission_ready` 恒为 false。

前台目标进程名为当前桌面宿主 `yonder-desktop` 或包名 `Yonda` 时，探针输出 `own_application_excluded=true`、`reason=own_application`，并跳过 SDK 对照。这是 Spike 的保守拒绝检查，不是生产级可执行文件身份校验。

`-StartDelaySeconds N` 在等待期间每 100 毫秒只读检查一次前台进程，输出 `yonder_foreground_seen_during_delay`。该布尔值只用于诊断小龙是否曾短暂成为前台；候选和拒绝结果仍按等待结束后的两次稳定读取计算。验证自身应用拒绝时，可在等待期间从系统托盘选择“显示小龙”，保持小龙为前台直到探针结束。预期 `own_application_excluded=true`、`reason=own_application`、`sdk_read_status=skipped_target_rejected`。

`-WaitForYonderForegroundSeconds N` 改为等待小龙实际取得前台（最多 60 秒），一旦见到就立即进行稳定读取；超时直接输出 `reason=yonder_foreground_timeout` 并跳过 SDK，不采其他窗口。它与 `-StartDelaySeconds` 互斥。运行：`powershell.exe -NoProfile -ExecutionPolicy Bypass -File D:\workspace\yonder\spikes\cua-windows-admission\probe-foreground.ps1 -VerifySdk -WaitForYonderForegroundSeconds 30`，再从托盘点“显示小龙”。当 SDK 原始读取成功但后续目标稳定性未证明时，`sdk_list_match_raw`/`sdk_observe_call_ok_raw` 保留原始结果，组合判定仍为 false，`reason=target_unstable_after_sdk`。

该探针还通过目标/自身进程 token 的 `TokenIntegrityLevel` 只读比较完整性级别；读取失败或目标更高时，`target_candidate=false` 且跳过 SDK 读取。`-IntegrityFault unavailable|higher` 只模拟门禁分支，不创建提权进程；真实高完整性窗口的拒绝仍需原生样本。参见 [Microsoft GetTokenInformation](https://learn.microsoft.com/en-us/windows/win32/api/securitybaseapi/nf-securitybaseapi-gettokeninformation) 与 [SendInput 的 UIPI 限制](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-sendinput)。

真实高完整性目标的手动测试在**普通权限 PowerShell** 中执行探针，追加 `-StartDelaySeconds 5` 后立即切换到已打开的管理员权限窗口，并保持其为前台直到命令结束。启动延时只推迟采样，不请求提权；输出只含比较结果，不含窗口标题、PID 或完整性 RID。预期 `reason=higher_integrity`、`target_candidate=false`、`sdk_read_status=skipped_target_rejected`；如果回到普通窗口，样本无效。

输出包含 `own_integrity_band` 和 `target_integrity_band`（封闭类别），用于核对测试条件。真实管理员窗口样本需看到 `own_integrity_band=medium`、`target_integrity_band=high`；两端同为 `medium` 或同为 `high` 都不构成跨完整性级别拒绝证据。

传入 `-VerifySdk` 后，探针通过 Windows Node 调用仓库锁定的 `@trycua/cua-driver@0.25.0` 的 `metadata`、`list_windows` 和 `get_window_state`，并在调用后复查前台 HWND 与进程启动时间。SDK 返回窗口列表中的 PID/HWND 仅在进程内比对，输出只包含结构键名、计数和匹配状态。`sdk_target_match=true` 与 `sdk_observe_ok=true` 只证明这次只读目标对照；不证明动作期间窗口代际、输入归属或安全准入。

关联 [CU-S6](../../docs/specs/epic-CU/story-CU-S6/README.md) 与 Proposed AD-CU-09。基础运行：`powershell.exe -NoProfile -ExecutionPolicy Bypass -File D:\workspace\yonder\spikes\cua-windows-admission\probe-foreground.ps1`；SDK 对照追加 `-VerifySdk`。Windows PowerShell 5.1 要求脚本的 `param` 位于首行，避免无 BOM UTF-8 中文注释影响参数识别。

`probe-lifecycle.ps1` 启动已有的 IDENTITY-01 受控窗口样本，先用 SDK 只读确认目标和同属性诱饵，再让样本关闭目标并创建替代窗口，最后重读旧目标、新目标与诱饵，并对旧目标调用只读 `get_window_state`。它只向样本进程写入 `replace` 控制命令，不向桌面派发输入；输出不包含 PID、HWND 或窗口内容。`old_target_absent_from_sdk_list` 和 `stale_get_window_state` 只描述本次无 HWND 复用的重建样本，不证明窗口代际机制。运行：`powershell.exe -NoProfile -ExecutionPolicy Bypass -File D:\workspace\yonder\spikes\cua-windows-admission\probe-lifecycle.ps1`。

`probe-other-process-injection.ps1` 同时启动 Windows 原生输入观察器和独立注入测试进程；后者仅用 `SendInput` 发送一次 F24 抬键事件，无按下事件、正文或鼠标动作。先用 `cargo build --locked --manifest-path spikes/agent-desktop-driver/Cargo.toml --bin native-input-observer-probe --bin native-input-injector-probe` 构建，再运行 `powershell.exe -NoProfile -ExecutionPolicy Bypass -File D:\workspace\yonder\spikes\cua-windows-admission\probe-other-process-injection.ps1`。结果仅证明本次 `LLKHF_INJECTED` 分类可见；未证明注入者身份、钩子持续健康或产品抢占门禁。

同一构建可运行 `native-input-observer-probe.exe 500 --detach-observer`：诊断线程主动卸载两个钩子后仍继续运行，再启动独立注入进程。此故障注入证明线程存活检查无法检测钩子已脱离；它不是 Windows 系统自发静默移除的证据，也不提供恢复机制。

`probe-raw-input.ps1` 以隐藏的本地窗口注册键盘与鼠标 Raw Input，仅统计 `WM_INPUT` 及 `RAWINPUTHEADER` 的类型和设备句柄是否为空，不输出按键或设备标识。`-InjectF24` 会同时启动低级钩子观察器和独立 F24 抬键注入进程。实测注入事件在 Raw Input 通道也出现；因此不能把 `WM_INPUT` 直接解释为物理用户输入，设备句柄为空也不能单独判定来源。运行：`powershell.exe -NoProfile -ExecutionPolicy Bypass -File D:\workspace\yonder\spikes\cua-windows-admission\probe-raw-input.ps1 -DurationMs 2000 -InjectF24`。

`-DetachHook` 另运行受控故障对照：观察器在 500 毫秒后主动卸载低级钩子，再由独立测试进程发送一次 F24 抬键；Raw Input 继续采样至少 1500 毫秒。输出 `cross_channel_discrepancy_candidate`，只比较聚合计数，不声称事件级对应或持续钩子健康。运行：`powershell.exe -NoProfile -ExecutionPolicy Bypass -File D:\workspace\yonder\spikes\cua-windows-admission\probe-raw-input.ps1 -DurationMs 2000 -DetachHook`；不能与 `-InjectF24` 同时使用。

`probe-f24-correlation.ps1` 在同一诊断进程内同时注册 Raw Input 键盘与低级键盘钩子，只记录受控 F24 抬键的计数及两个回调的时间差；独立测试进程在 1 秒后发送一次 F24 抬键。`-DetachHook` 在发送前主动卸载钩子，观察 Raw Input 是否仍收到该事件。运行：`powershell.exe -NoProfile -ExecutionPolicy Bypass -File D:\workspace\yonder\spikes\cua-windows-admission\probe-f24-correlation.ps1`，故障对照追加 `-DetachHook`。输出不含输入正文、设备标识或原始时间戳。单次同键值时间配对不证明来源认证、生产钩子持续健康或零漏分；`admission_ready` 固定 false。

`probe-package-provenance.ps1` 只读核对本机 Node 版本、trycua 锁文件/安装包版本及 Windows 二进制 Authenticode 状态。它不构建分发包，`distribution_ready` 固定为 false；`Valid` 只表示当前文件的签名校验状态，不等同 Yonder 产品签名或安装验收。运行：`powershell.exe -NoProfile -ExecutionPolicy Bypass -File D:\workspace\yonder\spikes\cua-windows-admission\probe-package-provenance.ps1`。

`verify-npm-tarballs.py` 从 `apps/desktop/cua/package-lock.json` 读取 Windows 便携运行时五个 npm 包的固定版本与 tarball URL，下载到内存并核对 SHA-512，再逐文件对比 tarball 与当前 `node_modules`。不解包到磁盘，也不执行包内代码；输出只包含包名、计数和布尔值。运行：`python3 spikes/cua-windows-admission/verify-npm-tarballs.py`。它只验证锁定发布包与本机安装内容，不覆盖 Node 来源、Yonder 正式安装包或自身签名，`distribution_ready` 固定 false。

`probe-portable-runtime.ps1` 将 Node、五个当前 Windows 所需包和产品 Worker 复制到独立临时目录，核对关键文件 SHA-256，用复制出的 Node 从临时目录加载 SDK 并只读调用 `metadata()`；接着启动复制出的 Worker，只提交不存在的工具名，验证它在目标读取/动作前拒绝且无观察文件，最后清理临时目录。只验证便携目录启动与保守拒绝，不生成或签署产品包。运行：`powershell.exe -NoProfile -ExecutionPolicy Bypass -File D:\workspace\yonder\spikes\cua-windows-admission\probe-portable-runtime.ps1`。

`probe-product-gateway-read-only.ps1 -AgentId <已启用AgentID>` 仅向正在运行的 Windows 产品 Named Pipe 发送 `gateway.hello`，核对 `computer.execute=dependency_missing`；不会创建任务或执行 `computer.step`。Agent ID 由调用方提供，探针不输出身份。未登记/禁用身份会被产品 Gateway 拒绝，不能作为 CUA 能力结果。

`sdk-target-binding-inventory.mjs` 用 Windows Node 只读调用锁定 SDK 的 `metadata()` 与 `listToolsJson()`，输出指定动作是否接受 PID、window ID、element token 与 desktop scope；不调用 `callTool()`。运行：`node.exe spikes\cua-windows-admission\sdk-target-binding-inventory.mjs apps\desktop\cua\node_modules\@trycua\cua-driver\dist\index.js`。输入 schema 不证明交付点身份约束。
