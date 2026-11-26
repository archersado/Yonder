# CX-S2 圈选提问

Story: CX-S2  
Epic: CX  
Status: verifying
OpenSpec: cx-s2-windows-attachment-delivery

## 设计文档

- [产品需求](product-requirements.md)
- [架构设计](architecture-design.md)
- [视觉交互设计](visual-interaction-design.md)

## 当前状态与前置条件

用户可理解名称确定为“圈选提问”，不再使用“指针模式”。macOS既有子范围不变。Windows 96 DPI负坐标副屏及192 DPI主屏WGC统一样本均连续三次通过；按2026-11-04用户要求，Preview扩围至已验证的96/192 DPI，其他DPI安全降级为无图确认。应用切换、来源应用、物理断开及其他高DPI仍是后续门禁。

2026-11-04后续实机反馈仍出现“圈选后图片未显示”。现有证据分别证明Windows WGC像素捕获、高DPI确认卡与通用附件协议，但没有用同一次正式产品运行闭合“真实圈选→确认卡显示本轮PNG→同一AgentSession收到并解码附件→accepted后清理”。已建立[Windows附件交付闭环Change](../../../../openspec/changes/cx-s2-windows-attachment-delivery/proposal.md)；本Change先复现并分类失败阶段，再在Accepted AD-CX-01/02边界内修复，不以独立捕获探针或macOS附件证据代替Windows产品E2E。

## OpenSpec 与验证

[Windows附件交付闭环Change](../../../../openspec/changes/cx-s2-windows-attachment-delivery/proposal.md)已建立proposal/design/tasks/delta spec，待实现失败复现、受控本地Agent附件接收器和Windows正式产品原生矩阵；实现完成后必须创建独立Verification Goal，PASS前不得Archive或据此宣称CX-S2完整通过。

已创建 [cx-s2-region-capture-spike](../../../../openspec/changes/cx-s2-region-capture-spike/proposal.md)。不得直接复制参考插件的全屏常驻覆盖层、全局输入监听或云端会话实现。[Windows 100% DPI受限产品接线](../../../../openspec/changes/archive/2026-11-03-cx-s2-windows-region-capture/proposal.md)已由非实现者复核PASS并归档；完整CX-S2仍保持`verifying`。

[Windows 200% DPI扩围Change](../../../../openspec/changes/archive/2026-11-04-cx-s2-windows-high-dpi/proposal.md)已完成192 DPI真实样本、产品共享Rust模块和确认卡验证，并由非实现者复核PASS；不扩大到其他缩放或完整Story。

[macOS Preview Change](../../../../openspec/changes/archive/2026-09-20-cx-s2-macos-preview/proposal.md)已归档。跨显示器和 Windows 保留后续门禁。

[macOS Preview 验证目标](../../../../openspec/changes/archive/2026-09-20-cx-s2-macos-preview/verification-macos.md)已由非实现者复核PASS并归档。该结论只覆盖macOS单显示器的选择、临时截图、确认卡与清场；完整CX-S2继续保持`verifying`，Agent提交、多显示器、Windows等范围仍需后续Change。

[Agent 会话临时附件 Spike](../../../../openspec/changes/archive/2026-09-20-cx-s2-agent-attachment-spike/proposal.md)与独立复核已PASS并归档，AD-CX-02已Accepted。[圈选提交产品Change](../../../../openspec/changes/archive/2026-09-20-cx-s2-agent-attachment-submit/proposal.md)已完成能力协商、Rust协议、同会话附件传输与确认卡发送；macOS原生四结果与独立Verification Goal均PASS并归档。Windows、多显示器和云端产品WSS仍是后续门禁，因此完整CX-S2保持`verifying`。

[无截图文字提交Change](../../../../openspec/changes/archive/2026-09-20-cx-s2-text-only-submit/proposal.md)已完成直接点击与屏幕录制权限缺失后的“仅提问”路径；macOS原生accepted/rejected/unknown、临时未授权bundle与独立Verification Goal均PASS并归档。

[圈选前暂停Change](../../../../openspec/changes/archive/2026-09-21-cx-s2-pause-before-select/proposal.md)已完成：CUA持有前台桌面租约时先提交可信`pause`并确认步骤边界停止，再显示圈选层；小龙、托盘、unknown拒绝与无租约回归的macOS证据及独立Verification Goal均PASS并归档，不触发定位或Recording。

当前归档路径：openspec/changes/archive/2026-09-21-cx-s2-voice-submit/

[圈选语音提交Change](../../../../openspec/changes/archive/2026-09-21-cx-s2-voice-submit/proposal.md)已完成：在既有确认卡内显式开始macOS语音，部分转写只显示，最终非空转写复用当前selection提交与附件清理并自动发送；带图、无图、取消和普通direct语音均经独立原生复核PASS，且没有双投递。关闭、取消、重新圈选和超时都会停止本轮收音。

[确认卡来源应用Change](../../../../openspec/changes/archive/2026-09-21-cx-s2-source-application/proposal.md)已归档：在用户显式启动时读取一次前台应用显示名称，只在本轮PreviewSession和确认卡内显示；重新圈选保留原来源，结束即清零，不进入Agent正文、日志或数据库。macOS真实前台应用路径与数据边界经独立Verification Goal复核PASS。

[应用切换清场Change](../../../../openspec/changes/archive/2026-09-22-cx-s2-app-switch-cleanup/proposal.md)已归档：macOS可见圈选层或确认卡切换应用时统一清场；截图流程主动隐藏窗口时不会误清场，当前`dev`正式预览bundle连续两次独立复核PASS。Windows保留后续门禁。

2026-10-15：[截图隐藏激活竞态修复 Change](../../../../openspec/changes/archive/2026-10-15-cx-s2-capture-activation-race/proposal.md)已完成并通过独立 macOS Verification Goal：截图主动隐藏保留 `Capturing` 会话和图片确认卡，选择中与确认卡中真实应用切换仍清场，取消后重新打开不存在旧预览。结构化证据不含截图内容；Windows、多显示器、物理显示器断开和运行中撤权仍沿用既有门禁，完整 CX-S2 保持 `verifying`。

2026-09-22：[显示器参数变化清场Change](../../../../openspec/changes/cx-s2-display-change-cleanup/proposal.md)已实现并在macOS主显示器模式变化样本中PASS；原生关闭路径先完成清场时与屏幕通知共享同一不变量。物理显示器断开、副屏/负坐标、运行中撤权与Windows仍保留门禁。

2026-09-18 macOS单显示器子范围PASS：公开ScreenCaptureKit区域API对自绘无敏感窗口的像素尺寸、2倍缩放与四色校验连续三次通过，截图不落盘且无进程残留。全新临时bundle身份的未授权预检连续两次返回`permission-required`，没有请求权限或截图。非激活选择层的合成Esc/超时清场与CGHID选区拖动均连续三次通过。详见 [macOS Verification Goal](../../../../openspec/changes/cx-s2-region-capture-spike/verification-macos.md)。副屏/负坐标、运行中撤权、物理显示器断开、物理键盘/鼠标和Windows仍未验证。
