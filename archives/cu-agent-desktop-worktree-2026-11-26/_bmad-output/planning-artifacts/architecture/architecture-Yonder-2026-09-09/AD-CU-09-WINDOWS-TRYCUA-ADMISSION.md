# AD-CU-09 Windows trycua 产品准入验证

状态：Proposed；日期：2026-11-09。关联 AD-CU-05、AD-CU-07/08、CU-S2、CU-S6。Architecture Impact：Windows 产品 CUA 目标解析与输入观察责任链。

## 待决决策

用户 2026-11-09 要求推进 Windows CUA 产品闭环。现行 AD-CU-05 只接受 macOS 接线，Windows 明确返回 `dependency_missing`。本记录批准先在隔离 Spike 验证 Windows 路线；它不修改 AD-CU-05 已接受的产品行为，不授权在 `TaskHost` 注入 `ComputerUsePort`。

首选验证对象是现有 `@trycua/cua-driver@0.25.0` 和受监管 Node Worker。CU-S5 的 agent-desktop v2 仍为隔离候选，不因本记录成为产品第二执行栈。产品 Apply 必须另建 Story、OpenSpec，并在本 ADR 接受后实施。

## 准入条件

1. Windows 宿主只从当前输入桌面的唯一、可见、非 Yonder 顶层窗口产生可信 `WorkTarget`；冻结窗口身份与进程实例，在动作交付前后验证，目标变化或权限不匹配时拒绝。不得让 Agent 提交 PID、HWND 或路径。
2. 宿主独立输入观察器须在普通用户鼠标、键盘、修饰键、其他进程注入、当前 Worker 合成输入、观察器故障、桌面/会话切换中保持零漏分的保守分类。未知来源冻结。低级钩子和 `dwExtraInfo` 不能单独构成可靠归属。
3. Windows 与 macOS 用同一任务语义验证 Gateway→任务→唯一桌面租约→Worker→逐步 Observe→取消/用户抢占→持久化结果；Windows 普通权限 fixture、记事本和文件资源管理器为固定样本，高完整性目标必须拒绝。macOS 复核已有基线并运行等价故障样本。
4. 验证打包制品的 Node/SDK 来源、锁文件、签名责任和清理；没有生产签名不能声称分发完成。独立 Verification Goal 通过后，本 ADR 才能转为 Accepted 并允许产品 Apply。

## Spike 门槛

CU-S6 截止日为 2026-11-16。先只读目标/输入诊断，不派发 CUA 动作；任何诊断结果都不得把 `admission_ready` 置为 true。若观察器存活与归属、目标连续性或双平台证据无法证明，维持 Windows `dependency_missing`，记录 Rejected 或延续为明确的新候选决策，不以缩小固定样本宣称通过。

## 依据

2026-11-09 Windows 中期证据：独立进程 `SendInput` F24 抬键在钩子正常时被计为未知注入；主动卸载两个低级钩子而保留消息线程后，同样事件未计数，线程与输入桌面检查仍显示正常。详见 [CU-S6 证据](../../../../docs/specs/epic-CU/story-CU-S6/evidence/README.md)。因此，当前仅靠线程/桌面存活的观察方案不满足准入条件 2，须补充独立钩子健康证明及归属机制后重测；本 ADR 保持 Proposed，产品 Windows CUA 保持未接线。主动卸载不等同于系统自发静默移除。

同日 Raw Input 对照发现：受控 `SendInput` F24 抬键既触发低级钩子的注入标记，也触发 `WM_INPUT` 键盘事件，设备句柄为空。故 Raw Input 事件不能直接等同真实用户输入；“Raw Input 接管物理输入、低级钩子仅监视注入”仍需更严格的来源关联、失效和双平台验证，当前不改变准入结论。

2026-11-13 [双通道故障对照](../../../../docs/specs/epic-CU/story-CU-S6/evidence/README.md)：主动卸载低级钩子后，受控 F24 抬键在 Raw Input 中计为 1、钩子计为 0；正常对照两者各计为 1。聚合差异可提示本次受控故障，但没有事件级关联、独立来源认证或持续检测延迟界限，不能将此作为 `hook_health_proven=true` 的依据。条件 2 继续未满足，产品 Port 保持关闭。

后续[单事件时间配对诊断](../../../../docs/specs/epic-CU/story-CU-S6/evidence/windows-f24-event-correlation-control-2026-11-13.json)把两个回调移到同一进程，仅针对受控 F24 抬键记录时间差：正常样本两通道各 1 次，间隔 1.0645 毫秒；[主动卸载样本](../../../../docs/specs/epic-CU/story-CU-S6/evidence/windows-f24-event-correlation-detached-2026-11-13.json)仍为钩子 0、Raw Input 1。这缩小了此前“只有聚合计数”的诊断缺口，但相同键值与短时间窗不构成唯一事件身份，也不证明真实用户/Worker 来源认证、持续健康或零漏分。条件 2 仍未通过。

同日 Windows 开发机来源探针确认 Node/trycua 版本与锁文件一致，三个既有 Windows 二进制的 Authenticode 状态为 `Valid`；但它没有验证 npm tarball 与已安装内容的逐字节映射，也没有 Yonder Windows 产品包与签名身份。准入条件 4 的产品分发责任链仍未满足；见 [结构化证据](../../../../docs/specs/epic-CU/story-CU-S6/evidence/windows-package-provenance-read-only-2026-11-13.json)。

2026-11-14 的[五包发布来源复核](../../../../docs/specs/epic-CU/story-CU-S6/evidence/windows-npm-tarball-verification-2026-11-14.json)补齐上述 npm tarball 缺口：锁定发布包的 SHA-512 均匹配，五个包的 172 个普通文件与本机安装内容逐一匹配、无额外文件。该结果仅验证开发机依赖内容；Node 下载来源、Yonder Windows 正式包、自身签名身份及安装/卸载清理仍未验证，条件 4 整体不通过。

独立临时目录另成功复制并加载 Node/trycua 的 Windows 最小运行时，调用只读 `metadata()` 后清理；关键复制文件哈希一致。该结果缩小了“研发目录意外依赖”的风险，但不是产品 Worker 闭环或正式分发样本，仍不改变条件 4 的未通过判定；见 [便携运行时证据](../../../../docs/specs/epic-CU/story-CU-S6/evidence/windows-portable-runtime-read-only-2026-11-13.json)。

同一便携目录进一步启动复制出的产品 Worker，并以不存在的工具名验证其在目标读取/动作前保守拒绝、退出且无观察文件；这只覆盖初始化和未知工具分支，不覆盖真实任务、取消、抢占或动作后 Observe。条件 3/4 仍未通过；见 [Worker 拒绝证据](../../../../docs/specs/epic-CU/story-CU-S6/evidence/windows-portable-worker-reject-2026-11-13.json)。

运行中的 2026-11-10 Windows 调试构建经现有已启用 Agent 身份只读 `gateway.hello` 返回 `computer.execute=dependency_missing`；这从产品入口确认当前未接线，不是未来构建或正式包的验证。详见 [Gateway 结构化结果](../../../../docs/specs/epic-CU/story-CU-S6/evidence/windows-product-gateway-read-only-2026-11-13.json)。

用户回传的手动操作样本分别观察到 232 个 Raw Input 鼠标事件，以及 23 个设备句柄非空的键盘事件。它们证明两个通道可在本机收到操作，但缺少逐事件关联和零漏分证明。设备句柄为空/非空仅为本次样本差异，不得升格为通用来源判定规则。

窗口身份方面，受控隐藏窗口替换 512 次仅观察到低位槽位复用、完整 HWND 变化；本次重复启动的精确复用长搜索中止。因此准入条件 1 的完整 HWND 复用仍未验证，不能用“旧 HWND 在一次普通重建后被拒绝”代替窗口代际证明。

另有 [CU-S4 既有完整搜索](../../../../docs/specs/epic-CU/story-CU-S4/evidence/windows-hwnd-reuse-bounded-probe-2026-11-05.md)达到 70,000 次且未命中完整 HWND 复用。它只限制该受控样本的观测范围，不改变窗口代际未证明的判定。

目标权限方面，CU-S6 前台只读探针已比较自身与目标 token 完整性级别，并在模拟的不可读/更高完整性分支拒绝候选及跳过 SDK。2026-11-10 用户回传真实 `medium→high` 前台样本，候选拒绝且 SDK 未读取；该权限子项取得原生只读证据。窗口对象代际仍未证明，准入条件 1 整体未通过。

2026-11-13 用户回传真实 Yonder 前台样本：探针两次读取稳定，识别自身应用并拒绝候选，`reason=own_application`，SDK 未读取；自身应用排除子项取得原生证据。当前排除仅按进程名，未证明产品级身份认证或窗口代际；条件 1 整体仍未通过。详见 [结构化结果](../../../../docs/specs/epic-CU/story-CU-S6/evidence/windows-foreground-own-application-2026-11-13.json)。

同日 [目标身份调用点审计](../../../../docs/specs/epic-CU/story-CU-S6/evidence/windows-target-identity-callsite-audit-2026-11-13.md)核对锁定 SDK Windows 工具输入 schema、产品 Worker 的先 Observe 后动作顺序及 Microsoft 的 HWND/UIA 对象身份限制。动作虽可接受 PID/window ID，但现有证据不证明最终交付仍绑定原窗口对象；完整 HWND 复用及原生动作交付约束仍缺。该审计不能作为误投递证据，也不能放行条件 1。

后续[原生交付边界审计](../../../../docs/specs/epic-CU/story-CU-S6/evidence/windows-sdk-native-delivery-boundary-audit-2026-11-13.md)确认 JSON 动作参数经锁定 SDK 的 UniFFI JS 包装进入 Windows DLL 的 `call_tool` 导出。DLL 完整自动分析在 330 秒内未完成，原生窗口身份复查和最终投递约束仍未知；这既不能证明安全，也不是误投递证据。条件 1 判定不变。

2026-11-14 [DLL 分析重试](../../../../docs/specs/epic-CU/story-CU-S6/evidence/windows-native-analysis-timeout-2026-11-14.md)提高服务端分析期限后又遇到客户端 450 秒调用上限，仍无完整原生调用图；不重复未完成调用，不把超时当成目标行为证据。条件 1 判定不变。

另有 [desktop scope 路由审计](../../../../docs/specs/epic-CU/story-CU-S6/evidence/windows-desktop-scope-route-audit-2026-11-13.md)：Accepted AD-CU-05 明确允许 SDK `scope=desktop` 透传，协议亦接受；当前 Worker 在此分支不注入前台目标 PID/window ID。Windows 条件 1 如何覆盖此类动作尚未定案。不能在 CU-S6 Spike 中擅自改变已接受的 macOS/协议行为；Windows 产品 Apply 前必须先以 Architecture Decision 明确其目标安全语义或按动作类型拒绝，并更新 Story/OpenSpec。

2026-11-13 的[动作作用域准入提案](../../../../docs/specs/epic-CU/story-CU-S6/evidence/windows-action-scope-admission-proposal-2026-11-13.md)建议 Windows 产品候选仅考虑可由宿主注入可信窗口目标的动作；`scope=desktop` 和没有窗口目标字段的 `launch_app` 暂列为不支持，保留 macOS 既有语义。记事本与文件资源管理器仍作为完整固定任务样本，由独立 fixture 准备不等于验证应用启动能力。此项仍是待审方案：正式定案前须处理与 AD-CU-05 通用透传条款的关系，并补足 SDK 最终交付点身份约束证据；不得据此转 Accepted 或缩减原始产品需求。

2026-11-16 到期前[Windows 只读复核](../../../../docs/specs/epic-CU/story-CU-S6/evidence/README.md)再次确认前台目标与 SDK 可在一次采样中匹配、旧窗口重建后被拒绝、当前安装包版本和二进制签名状态一致；但窗口代际、最终动作交付身份、输入归属、双平台任务闭环和正式产品分发均未通过。已建立[独立 Verification Goal](../../../../openspec/changes/cu-s6-windows-trycua-admission/verification-goal.md)，尚无独立签署结果。本 ADR 保持 Proposed，Windows 产品 CUA 继续 `dependency_missing`；截止规则不变。

- [AD-CU-05](AD-CU-05-AGENT-COMPUTER-GATEWAY.md) 的产品 Gateway 与 macOS 范围。
- [CUA Driver 对照结果](../../../../spikes/cua-driver-comparison/RESULTS.md) 的 Windows 普通权限、UIPI 和 Worker 证据。
- [CU-S5 来源门禁复核](../../../../docs/specs/epic-CU/story-CU-S5/evidence/v2-source-gate-recheck-2026-11-09.md) 与 AD-CU-08 的隔离边界。
