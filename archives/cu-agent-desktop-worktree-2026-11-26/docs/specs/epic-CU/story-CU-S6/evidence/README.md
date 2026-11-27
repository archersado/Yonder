# CU-S6 Windows 只读目标证据

2026-11-09 在 Windows PowerShell 运行 `spikes/cua-windows-admission/probe-foreground.ps1`，退出码 0，结构化结果见 [JSON](windows-foreground-read-only-2026-11-09.json)。探针在 100 毫秒间隔内两次读到同一前台根窗口，窗口可见、外框非空且进程实例可读；当前线程桌面与输入桌面的只读名称也一致，因此 `target_candidate=true`。桌面名称一致不证明目标窗口对象代际或动作期间持续稳定。

本探针没有证明窗口对象代际、输入归属、动作交付或用户接管，`admission_ready=false`。没有记录窗口标题、进程 ID、路径、截图或输入内容。结果只证明单次只读候选可取，不能外推为可接线的 Windows CUA Port；仍需按 CU-S6 固定样本和独立 Verification Goal 验证。

同日追加 [trycua SDK 只读对照](windows-trycua-sdk-read-only-2026-11-09.json)：仓库锁定 `@trycua/cua-driver@0.25.0`，Windows Node v24.22.1；探针从同一前台候选调用 SDK `metadata`、按 PID 调用 `list_windows`，再按精确 PID/HWND 调用 `get_window_state`（关闭截图），调用后复查前台 HWND 与进程启动时间。此次 `sdk_read_status=matched`、`sdk_target_match=true`、`sdk_observe_ok=true`、`target_still_stable=true`。此前一次读到 `not_found`，原因尚未判定；不能把一次成功等同稳定的产品目标解析。Node 便携包经 SHA-256 与 Node 官方 v24.22.1 清单核对；安装在 Windows 用户目录，不属于产品打包证据。全程未派发输入。

同一会话再次连续运行三次 `-VerifySdk`，三次均为 `matched`、`sdk_target_match=true`、`target_still_stable=true`。这些是相同环境下的重复只读样本，不覆盖窗口销毁重建、同属性诱饵、权限拒绝或输入抢占门槛。

另运行 [受控窗口生命周期样本](windows-trycua-lifecycle-read-only-2026-11-09.json)：初始目标与同属性诱饵都在 SDK 窗口列表中；通过样本进程自身的 `replace` 命令关闭目标并创建替代窗口后，旧 HWND 不在 SDK 列表，新目标与诱饵仍在。直接对旧 PID/HWND 调用只读 `get_window_state` 返回 `isError=true`，记为 `stale_get_window_state=rejected`。此次替代窗口没有复用旧 HWND，故该拒绝结果不能外推到 HWND 复用。探针没有派发桌面输入，也没有尝试旧目标动作；窗口代际仍未通过。

Windows Rust `native-input-observer-probe` 用 `cargo build --locked --manifest-path spikes/agent-desktop-driver/Cargo.toml --bin native-input-observer-probe` 编译成功。普通 500 毫秒[被动采样](windows-input-observer-passive-2026-11-09.json)显示观察线程存活、generation 未倒退；这次样本未观察到输入事件。随后用 `--stop-observer` 主动向诊断线程发送 `WM_QUIT`，再采样得到[故障结果](windows-input-observer-fault-2026-11-09.json)：`thread_exit_marked_lost=true`、`fault_detected=true`、`diagnostic_thread_running_after=false`、`thread_or_desktop_lost=true`，`admission_ready=false`。`thread_exit_marked_lost` 在后续 `sample()` 调用前读取，证明是消息循环退出路径自身设置 lost 状态。两次均未派发桌面输入。

该故障样本只证明线程显式退出可检测；Windows 低级钩子静默移除、输入归属、真实用户/其他注入区分和 macOS 对照仍缺证据。`hook_health_proven=false`、`driver_attribution_proven=false`，不得据此接入产品输入抢占。

用户按手动测试指引，在 Windows PowerShell 运行 5 秒输入观察探针，并回传[原始结构化结果](windows-input-observer-user-sample-2026-11-09.json)：观察线程始终运行，`user_events_observed=342`、`unknown_injected_events_observed=0`，`admission_ready=false`。这表明钩子在该采样窗口记录到 342 个未标记注入的事件；回传结果未包含逐事件时间戳或独立输入来源证明，且探针自身报告 `human_input_sample_proven=false`，因此不能把计数当作“真实用户输入零漏分”的通过证据。

运行 [独立进程注入样本](windows-other-process-input-2026-11-09.json)：先编译 `native-input-observer-probe` 和 `native-input-injector-probe`，再由 `probe-other-process-injection.ps1` 启动两个进程。注入测试进程只发送一次 F24 抬键事件（没有按下事件），Windows `SendInput` 报告成功；观察器记录 `unknown_injected_events_observed=1`、`user_events_observed=0`，线程仍运行。该样本支持低级钩子能看见本次 `LLKHF_INJECTED` 标记，但钩子标记不含注入者身份；`driver_attribution_proven=false`、`hook_health_proven=false`、`admission_ready=false`。未建立产品 Worker 当前 attempt 与事件的可信绑定。

运行 [钩子主动卸载样本](windows-input-observer-detached-2026-11-09.json)：观察线程在保留消息循环的情况下卸载鼠标和键盘钩子，随后独立进程成功发送同一个 F24 抬键事件。结果 `hooks_detached_for_diagnostic=true`、`detached_injection_sent=true`、`detached_injection_observed=false`，但 `diagnostic_thread_running_after=true`、`thread_or_desktop_lost=false`。正常钩子路径在同次代码构建后复测仍能观察到 1 个注入事件。因此，单凭消息线程存活与桌面名称不变无法证明事件仍在被观察。该样本是主动卸载的诊断故障，不声称已复现 Windows 自发静默移除；`hook_health_proven=false`，产品准入继续拒绝。

Raw Input 只读探针按 [Microsoft Raw Input 概述](https://learn.microsoft.com/en-us/windows/win32/inputdev/about-raw-input) 注册键盘/鼠标后台接收，并按 [RAWINPUTHEADER](https://learn.microsoft.com/en-us/windows/win32/api/winuser/ns-winuser-rawinputheader) 读取事件类型与设备句柄是否为空。[无注入基线](windows-raw-input-baseline-2026-11-09.json)的 2 秒样本键盘/鼠标计数均为 0；[独立进程注入对照](windows-raw-input-injected-2026-11-09.json)中，`SendInput` 成功、低级钩子计数 1 个未知注入事件，Raw Input 同时计数 1 个键盘事件且设备句柄为空。两次窗口内没有受控物理键盘操作。这个实测结果阻止“收到 `WM_INPUT` 即物理用户输入”的推断；设备句柄为空也不足以证明来源，Microsoft 文档允许某些输入的设备句柄为空。尚缺用户物理输入对照、队列溢出/桌面切换和双平台证据。

用户按 5 秒手动操作指引回传 [Raw Input 鼠标样本](windows-raw-input-user-mouse-2026-11-09.json)：`registration_succeeded=true`、`raw_mouse_events=232`、`raw_keyboard_events=0`、`raw_header_errors=0`，没有请求注入。该样本说明 Raw Input 通道在用户操作窗口内收到鼠标事件；没有键盘事件可用于键盘来源对照，也没有事件级设备来源核验。探针仍报告 `physical_source_proven=false`、`admission_ready=false`。

用户按 Shift 测试指引再次运行 5 秒探针并回传 [Raw Input 键盘样本](windows-raw-input-user-keyboard-2026-11-09.json)：`raw_keyboard_events=23`，其中设备句柄非空 23、为空 0，`raw_header_errors=0`。与受控注入样本的 1 个空设备句柄键盘事件形成观测差异；但计数没有逐事件时间戳或按键序列，不能证明这 23 个事件逐一对应用户操作，也不能由设备句柄非空推出所有 Windows 输入来源可被可靠归属。探针仍报告 `physical_source_proven=false`、`admission_ready=false`。

复用现有 `native-hwnd-reuse-probe` 的 [Windows 受控句柄搜索](windows-hwnd-reuse-search-2026-11-09.json)：构建成功，在同一进程中创建/销毁 512 次隐藏窗口。WinEvent 标记可见，观察到低 16 位槽位再次使用但完整 HWND 改变，`reuse_observed=false`、`window_generation_proven=false`。本次另启动 `--seek-exact` 长搜索，运行数分钟未结束后主动停止并清理残留探针进程，不将未完成运行视为证据。核对发现 [CU-S4 既有完整样本](../../story-CU-S4/evidence/windows-hwnd-reuse-bounded-probe-2026-11-05.md)已在 2026-11-05 跑满 70,000 次，仍未命中完整 HWND 复用；因此本次无需重复耗时搜索。两次样本均不能证明完整值永不复用或窗口代际安全。

前台探针新增目标/自身 token 的 `TokenIntegrityLevel` 只读比较。[普通权限候选](windows-foreground-integrity-read-only-2026-11-09.json)中 `integrity_readable=true`、`target_higher_integrity=false`、`integrity_permitted=true`，SDK 目标对照仍为 `matched`；`admission_ready=false`。在相同普通权限环境中分别注入[完整性信息不可读](windows-integrity-unavailable-fault-2026-11-09.json)和[目标更高](windows-integrity-higher-fault-2026-11-09.json)的门禁故障状态，两个样本均为 `target_candidate=false`、`sdk_read_status=skipped_target_rejected`。后两项只验证探针 fail-closed 分支，未创建或观察真实高完整性窗口；Windows 高完整性目标拒绝的原生验收仍未完成。

用户按真实管理员窗口测试指引回传[第一次前台结果](windows-foreground-user-admin-attempt-2026-11-09.json)：`target_higher_integrity=false`、`target_candidate=true`、`sdk_read_status=matched`。探针没有输出具体双方的级别类别，因此无法从这份结果判断是测试 Shell 自身提权，还是采样时前台并非高完整性窗口；此样本不能作为高完整性拒绝证据。2026-11-10 探针增加 `own_integrity_band` 与 `target_integrity_band` 封闭类别以定位测试条件，[本机普通权限基线](windows-integrity-band-baseline-2026-11-10.json)读到两端均为 `medium`，不输出 SID、RID、PID 或窗口标题。

用户随后回传[真实高完整性前台样本](windows-foreground-user-high-integrity-2026-11-10.json)：探针自身 `medium`，目标 `high`，`integrity_fault_injected=none`；结果 `target_candidate=false`、`reason=higher_integrity`、`sdk_read_status=skipped_target_rejected`。这证明本次真实高完整性窗口被只读探针拒绝。仍未验证产品 Port、动作派发、UIPI 异常、目标代际或输入归属；`admission_ready=false`。

前台探针增加 Yonder 自身进程名拒绝。当时运行的 `yonder-desktop` 进程存在可见主窗口，进程名命中排除集合；普通前台窗口复测仍为候选。该阶段尚未在小龙实际成为前台时采集 `reason=own_application` 的原生结果，因此当时不记为目标拒绝通过。进程名判断只用于 Spike 的保守拒绝，不是生产级身份校验。

尝试从后台 PowerShell 对小龙窗口调用 `SetForegroundWindow` 时，Windows 返回 `false`，前台窗口也未变为 Yonder；该次只读探针不计作自身应用拒绝样本。后来改用用户在探针等待期间手动激活小龙采集前台结果。

用户随后回传[小龙前台尝试结果](windows-foreground-user-yonder-attempt-2026-11-10.json)：`own_application_excluded=false`、`target_candidate=true`、`sdk_read_status=matched`，说明最终采样时仍是其他普通权限窗口。该结果不能证明自身应用拒绝。另用临时只读命中测试检查当前 200×200 小龙窗口，九个取样点的根窗口均属于 Yonder 进程，窗口未设置 `WS_EX_NOACTIVATE` 或 `WS_EX_TRANSPARENT`；这只能证明取样点可命中，不能证明用户操作后的前台状态。前台探针现于 `-StartDelaySeconds` 期间每 100 毫秒记录一次 Yonder 是否曾为前台，仅输出布尔值 `yonder_foreground_seen_during_delay`，用于区分未激活与短暂激活后失焦；最终目标仍以延时结束后的两次稳定读取为准。

2026-11-13 [Windows 原生复核](windows-recheck-2026-11-13.md)再次取得窗口重建旧 ID 拒绝、独立注入可见及钩子卸载后线程仍存活但漏事件的结果。目标代际、输入归属与观察器健康门槛仍未通过；`admission_ready=false`。

同日加入 Raw Input/低级钩子双通道故障对照：[主动卸载钩子](windows-raw-input-hook-detached-2026-11-13.json)时，受控 F24 抬键发送成功，钩子未观察到注入而 Raw Input 收到 1 个空设备句柄键盘事件；[正常钩子对照](windows-raw-input-hook-control-2026-11-13.json)中，两通道各收到 1 个对应类别事件。`cross_channel_discrepancy_candidate=true` 只表示本次聚合计数出现差异，没有事件级 ID/时间关联，不能排除同窗口内其他输入，也不能证明检测延迟、长期钩子健康或物理来源。两项均保持 `hook_health_proven=false`、`admission_ready=false`。首次启动故障模式时 WSL→PowerShell 互操作超时，重试成功；超时尝试未运行探针，不计作原生结果。

同日运行 [Windows 开发机分发来源只读探针](windows-package-provenance-read-only-2026-11-13.json)：`package.json`、锁文件及已安装的 trycua JS/Win32 x64 包均为 0.25.0，锁文件两项均含 `sha512` 完整性字段；本机 Node 为 v24.22.1，Node EXE、trycua SDK DLL 与原生 Node 模块的 Authenticode 状态均为 `Valid`。这只证明当前文件的元数据和 Windows 签名状态，未复核下载 tarball 到已安装二进制的逐字节映射，也未验证 Yonder 自己的 Windows 产品包、签名身份、安装/卸载及清理。`windows_product_bundle_verified=false`、`distribution_ready=false`、`admission_ready=false`。PowerShell 5.1 的 `ConvertFrom-Json` 无法直接处理该锁文件的空字符串 package 键，探针用 .NET `JavaScriptSerializer` 只读解析，不修改锁文件。

再运行 [临时便携运行时只读加载样本](windows-portable-runtime-read-only-2026-11-13.json)：将本机 Node、锁定的 trycua JS/Win32 x64 包、`@ubjs/core`、`@ubjs/node`、其 Win32 x64 包及产品 Worker 复制到独立临时目录；Node、Worker、SDK DLL 和原生模块的复制前后 SHA-256 一致。只从临时目录启动复制出的 Node，加载复制出的 SDK 并调用 `metadata()`，`sdk_module_loaded=true`、`metadata_ok=true`，退出后临时目录清理成功。该样本没有调用目标、截图或动作工具，也没有验证完整 Worker 任务、npm tarball 到安装内容的映射、Yonder 正式 Windows 包或签名。`distribution_ready=false`、`admission_ready=false`。

随后在同一便携目录中追加 [Worker 保守拒绝样本](windows-portable-worker-reject-2026-11-13.json)：复制出的 Node 启动复制出的产品 `cua_worker.mjs`，stdin 只提交一个明确不存在的工具名，不提供目标 PID/HWND。Worker 在 SDK `metadata()`/工具清单加载后返回 `action_known=false`、`action_succeeded=false`、`observe_valid=false`、`failure_stage=metadata`，正常退出，观察目录无文件且临时目录清理成功。此结果证明当前便携环境能启动 Worker 并拒绝本次未知工具；它没有调用目标、执行动作、Observe 或验证任务状态/取消/抢占，不能计入产品 CUA 闭环。

[小龙前台样本准备复核](windows-yonder-foreground-restart-2026-11-13.md)发现本会话最初没有运行中的 Yonder。启动现有调试构建后小龙窗口存在，但自动采样仍未观察到 Yonder 成为前台；自身应用排除仍待用户手动前台样本。

对运行中的 Windows 调试构建执行 [产品 Gateway 只读握手](windows-product-gateway-read-only-2026-11-13.json)：探针从本机 SQLite 以只读模式选择一个现有 `enabled` Agent 身份，且不输出该 ID；只向当前用户 Named Pipe 发送 `gateway.hello`。返回 `task.read=available`、`computer.execute=dependency_missing`，证明该运行中构建仍未开放 Windows CUA。先用未登记身份的诊断握手被 `-32003` 拒绝，未记为产品能力结果。此次不创建任务、不派发 `computer.step` 或桌面动作；调试构建时间为 2026-11-10，结果不代表尚未构建的后续源码版本或正式分发包。

用户再次回传 [8 秒小龙前台尝试样本](windows-foreground-user-unstable-2026-11-13.json)：`yonder_foreground_seen_during_delay=false`、`own_application_excluded=false`；起初外部窗口候选及 SDK 只读读取为 `matched`，但后复查 `target_still_stable=false`，所以组合判定 `sdk_target_match=false`、`sdk_observe_ok=false`。不能确定是前台 HWND 改变、进程实例不可读还是其他复查失败；不能把 `matched` 算稳定目标准入。旧探针仍把原因写为 `candidate_only`，现改为 `target_unstable_after_sdk`，并增加 SDK 原始读数与组合判定的区分字段。该用户样本保持原样存档，不回写新字段。

探针另增加 `-WaitForYonderForegroundSeconds`：等待指定时长，只有观察到 Yonder 实际成为前台才继续两次稳定读取；否则直接输出 [1 秒超时对照](windows-yonder-foreground-wait-timeout-2026-11-13.json)的 `reason=yonder_foreground_timeout`、`target_candidate=false`，不把其他窗口误记为本次自身应用测试。两种等待参数互斥，冲突时拒绝。超时对照仍不是自身应用拒绝通过样本。

用户随后回传 [Yonder 实际前台样本](windows-foreground-own-application-2026-11-13.json)：`yonder_foreground_seen_during_delay=true`、两次前台读取稳定、`own_application_excluded=true`、`target_candidate=false`、`reason=own_application`、`sdk_read_status=skipped_target_rejected`。这证明当前运行构建的 Yonder 自身窗口在本次原生只读探针中被拒绝，WIN-CUA-01 的自身应用排除子项通过。SDK 未调用，所以 `target_still_stable=false` 与 `sdk_target_match=false` 是未执行对照的缺省值，不表示本次目标发生漂移。进程名排除仍仅为 Spike 保守机制，不构成产品级可执行文件身份认证；窗口对象代际及整体准入仍未通过。

[Windows 目标身份调用点审计](windows-target-identity-callsite-audit-2026-11-13.md)结合锁定 SDK 的只读工具输入清单、当前 Worker 调用顺序和微软对象身份契约，确认现有证据无法证明观察对象与最终动作交付对象相同。工具输入支持 PID/window ID 不等同交付点原子身份约束；WIN-CUA-01 整体仍未通过。

[Windows desktop scope 路由审计](windows-desktop-scope-route-audit-2026-11-13.md)发现 Accepted AD-CU-05 允许 `scope=desktop` 透传，而现有 Worker 在该分支不注入 PID/window ID；Windows 准入必须先正式处理此路由与可信目标门槛的关系，当前不改既有产品行为。

[Windows 动作作用域准入提案](windows-action-scope-admission-proposal-2026-11-13.md)把窗口绑定动作、desktop scope 及无窗口目标字段的 `launch_app` 分别列出，并保持记事本/文件资源管理器固定样本。它是 AD-CU-09 下的待审设计，不是已通过的原生证据；窗口动作交付身份、输入归属、macOS 对照及正式产品包仍未通过。

同日运行[单事件时间配对正常样本](windows-f24-event-correlation-control-2026-11-13.json)和[钩子主动卸载样本](windows-f24-event-correlation-detached-2026-11-13.json)：两者都由独立测试进程发送一次 F24 抬键。正常样本在同一诊断进程的钩子和 Raw Input 各观察到 1 次，回调时间差 1.0645 毫秒；卸载样本钩子为 0、Raw Input 为 1。比先前聚合计数多了受控单事件的时间配对，但没有事件唯一身份或来源认证；若并发出现另一个 F24 事件，不能保证配对对象。主动卸载也不证明能发现系统自发失效或持续检测延迟。`hook_health_proven=false`、`source_attribution_proven=false`、`admission_ready=false`。

[锁定 SDK 原生交付边界审计](windows-sdk-native-delivery-boundary-audit-2026-11-13.md)确认产品 Worker 的 JSON 参数经生成的 UniFFI JS 绑定进入 Windows DLL `call_tool` 导出；DLL 完整自动分析超时，原生目标校验与最终投递对象仍未知。不能由 JS schema 或一次 Observe 推出交付点身份安全。

[2026-11-14 DLL 分析重试](windows-native-analysis-timeout-2026-11-14.md)提高 REA 服务端期限后仍碰到客户端 450 秒调用上限，未得到原生函数结果；会话已关闭。这不是 SDK 缺少校验代码的证据。

[五个锁定 npm 包逐文件复核](windows-npm-tarball-verification-2026-11-14.json)从锁文件 URL 获取发布 tarball，五项 SHA-512 均匹配，172 个包内普通文件与当前安装目录逐一匹配，差异与额外文件均为零。该结果补齐开发机 npm 包来源到安装内容的映射；Node 二进制、Yonder Windows 正式包、签名身份与安装/卸载仍未完成，`distribution_ready=false`。

2026-11-16 重新运行三个 Windows 只读探针：[前台目标](windows-foreground-recheck-2026-11-16.json)在本次普通权限样本中与 SDK 匹配、后置读取稳定，但 `window_generation_proven=false`；[受控重建](windows-lifecycle-recheck-2026-11-16.json)拒绝旧目标、替代窗口与诱饵可读，但本次没有完整 HWND 复用；[包来源](windows-package-recheck-2026-11-16.json)版本及现有二进制签名状态一致，Yonder 正式包与自身签名仍未验证。三项 `admission_ready=false`，不改变 AD-CU-09 条件 1～4 的未通过状态。
