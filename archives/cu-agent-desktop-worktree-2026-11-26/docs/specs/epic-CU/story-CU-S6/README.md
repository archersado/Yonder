# CU-S6 Windows trycua 产品准入 Spike

Story: CU-S6
Epic: CU
Status: implementing
OpenSpec: cu-s6-windows-trycua-admission

期限：2026-11-09 至 2026-11-16。关联 [AD-CU-09](../../../../_bmad-output/planning-artifacts/architecture/architecture-Yonder-2026-09-09/AD-CU-09-WINDOWS-TRYCUA-ADMISSION.md) 与 [OpenSpec](../../../../openspec/changes/cu-s6-windows-trycua-admission/)。

本 Story 验证现有 trycua 产品基线进入 Windows 所需的可信目标和输入抢占机制。当前只运行无副作用诊断；产品 `ComputerUsePort` 保持未装配。

2026-11-09：Windows 前台目标只读探针得到基础候选，当前线程桌面与输入桌面名称一致；窗口代际和输入归属均未证明，详见[证据](evidence/README.md)。

同日使用仓库锁定的 trycua 0.25.0 完成单次 SDK 只读窗口 ID 对照与 `get_window_state` 调用，目标及前台进程实例在调用后仍一致。结果仍是候选；`admission_ready=false`，产品 Windows CUA 仍未接线。

受控窗口目标销毁重建样本中，SDK 枚举排除了旧 HWND 并识别替代窗口，诱饵未消失；本次没有观察到 HWND 复用，窗口代际准入仍未证明。

Windows 输入观察器已取得被动存活与显式线程退出故障样本；失效后保守状态可见，但静默钩子移除与输入归属没有通过。

用户回传的 5 秒手动输入样本记录到 342 个未标记注入事件，观察线程持续运行；该聚合计数缺乏逐事件来源证明，`human_input_sample_proven=false`，不计为输入归属门槛通过。

独立进程 F24 抬键注入样本被 Windows 低级钩子计为 1 个未知注入事件；注入者身份和当前 Worker 归属仍未证明。

主动卸载钩子的故障样本显示：消息线程仍运行，但独立注入事件不可见。现有存活检查不足以担当产品准入依据，必须设计独立的钩子健康证明并重新验证。

Raw Input 对照中，独立进程的 F24 抬键也产生了 `WM_INPUT` 键盘事件；不能直接把 Raw Input 计数当作真实用户输入。

用户回传的 5 秒 Raw Input 样本收到 232 个鼠标事件、0 个键盘事件；鼠标通道可观察，物理来源与键盘样本仍未证明。

后续用户回传的 Shift 测试样本收到 23 个键盘事件，设备句柄均非空；这补齐了键盘通道可观察性，仍没有事件级来源和零漏分证据。

Windows 受控隐藏窗口搜索 512 次未出现完整 HWND 复用；目标代际门槛仍未覆盖该固定样本。

CU-S4 既有样本已完整搜索 70,000 次而未命中完整复用；该结果同样不构成窗口代际证明。

前台探针现在只读比较 token 完整性级别；普通权限窗口通过候选检查，模拟信息不可读和更高完整性时均拒绝并跳过 SDK。

2026-11-10 用户回传真实 `medium→high` 前台样本：探针拒绝候选并跳过 SDK；Windows 高完整性只读拒绝子项取得原生证据，完整目标准入仍未通过。

2026-11-13 [Windows 原生复核](evidence/windows-recheck-2026-11-13.md)再次确认：旧目标 SDK 只读调用拒绝，未知注入可见，而观察钩子卸载后线程仍存活却漏事件。目标代际和观察器健康仍未通过，Windows 产品 CUA 保持关闭。

同日 [Raw Input 双通道故障对照](evidence/README.md)在主动卸载钩子后观察到聚合计数差异，正常钩子对照则两通道各计到一次注入。该结果仅证明本次受控差异可见，未建立事件级关联或持续健康门禁；AD-CU-09 仍为 Proposed。

Windows [开发机运行时来源检查](evidence/windows-package-provenance-read-only-2026-11-13.json)确认锁定的 Node/trycua 版本及当前二进制签名有效；Yonder Windows 产品包与自身签名尚无验证，分发门槛仍未通过。

随后 [临时便携目录样本](evidence/windows-portable-runtime-read-only-2026-11-13.json)用复制出的 Node/SDK 独立完成只读 `metadata()` 并清理目录；正式 Windows 产品包、Worker 任务与签名责任仍待验证。

[便携 Worker 拒绝样本](evidence/windows-portable-worker-reject-2026-11-13.json)进一步证明未知工具在目标读取/动作前被拒绝、Worker 正常退出且未写观察文件；它不等于真实任务执行闭环。

[运行中 Windows Gateway 只读握手](evidence/windows-product-gateway-read-only-2026-11-13.json)确认 2026-11-10 调试构建仍向现有 Agent 报告 `computer.execute=dependency_missing`；未创建任务或执行动作。

用户 [8 秒前台尝试样本](evidence/windows-foreground-user-unstable-2026-11-13.json)未观察到 Yonder 成为前台，且外部目标在 SDK 调用后稳定性复查失败。探针已改为区分 SDK 原始读取与最终稳定判定，并提供限时等待 Yonder 真正前台的模式；该阶段尚无自身应用真实拒绝样本。

随后用户 [实际 Yonder 前台样本](evidence/windows-foreground-own-application-2026-11-13.json)取得 `own_application_excluded=true`、`reason=own_application`、SDK 跳过；自身应用排除子项通过。目标代际、输入观察和双平台整体准入仍未通过。

[desktop scope 路由审计](evidence/windows-desktop-scope-route-audit-2026-11-13.md)确认既有透传分支不注入窗口目标；Windows 准入前需正式处理它与可信前台目标门槛的关系，当前产品代码不变。

[Windows 动作作用域准入提案](evidence/windows-action-scope-admission-proposal-2026-11-13.md)列出窗口绑定动作、`scope=desktop` 和 `launch_app` 的不同门槛及固定样本影响。方案未获 Accepted，产品行为和 `admission_ready=false` 不变。

[F24 单事件跨通道对照](evidence/README.md)在正常钩子下得到一次时间配对，在主动卸载后得到 Raw Input 可见而钩子缺失；仍未证明真实用户来源、观察器持续健康或零漏分。

[锁定 SDK 原生交付边界审计](evidence/windows-sdk-native-delivery-boundary-audit-2026-11-13.md)把已确认调用路径定位到 Windows DLL 的 `call_tool` 导出；原生代码完整分析超时，最终交付点的身份约束仍未证明。

2026-11-14 [DLL 深度分析重试](evidence/windows-native-analysis-timeout-2026-11-14.md)碰到客户端调用期限，未取得原生函数结论。[五个 npm 包复核](evidence/windows-npm-tarball-verification-2026-11-14.json)则确认锁文件完整性与本机安装内容逐文件一致；正式 Windows 产品包仍未验证。

2026-11-16 到期前只读复核再次得到[前台候选](evidence/windows-foreground-recheck-2026-11-16.json)、[旧窗口拒绝](evidence/windows-lifecycle-recheck-2026-11-16.json)与[现有包签名状态](evidence/windows-package-recheck-2026-11-16.json)；全部仍报告 `admission_ready=false`。已建立[独立 Verification Goal](../../../../openspec/changes/cu-s6-windows-trycua-admission/verification-goal.md)供复核，当前硬门槛未通过且独立结果未签署。

- [产品需求](product-requirements.md)
- [架构设计](architecture-design.md)
- [视觉与交互设计](visual-interaction-design.md)
