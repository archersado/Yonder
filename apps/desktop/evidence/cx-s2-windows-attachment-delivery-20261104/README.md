# CX-S2 Windows 圈选附件交付实施证据

Story：CX-S2
OpenSpec：`cx-s2-windows-attachment-delivery`
证据日期：2026-11-04
性质：实现者证据，不代替独立 Verification Goal

## 根因与修复

正式产品会在调用捕获命令前隐藏圈选窗口。Windows 对隐藏窗口可能不再返回 `current_monitor`，旧实现因此进入 `capture-failed`，确认卡只能显示无图回退。修复改用该窗口仍可读取的物理外框位置和尺寸换算选区；没有改变协议、持久化、连接、状态所有者或支持的 DPI 白名单。

## 96/192 DPI accepted 闭环

运行 `verify-preview-image.ps1 -TargetDpi 96` 和 `verify-preview-image.ps1 -TargetDpi 192`，夹具先把独立Yonder进程移动到目标DPI显示器，再从正式桌宠入口启动圈选，以原生拖动完成选择，并用受控Named Pipe Agent声明`user_input_attachment`。`preview-result-96dpi.json`和`preview-result-192dpi.json`分别证明：

- 窗口 DPI 分别为96和192，确认卡的图片可访问节点可见且具有非空边界；
- 同一 AgentSession 按 begin、chunk、finish、`agent.input` 接收附件；
- Agent 将附件解码为非空 PNG（实际尺寸见结构化结果），`agent.input` 引用同一附件并返回 accepted；
- 产品进程、临时数据和测试 Agent 均完成清理或停用。

证据仅保留能力、阶段、DPI、尺寸、MIME、字节数、分块数、解码结果、输入结果和清理状态，不保存截图、问题正文、base64、完整哈希、本机路径或完整 Agent Payload。

## 回归结果

- Windows：`cargo test --locked -p yonder-desktop`，25项通过。
- 前端：`node --test apps/desktop/ui/*.test.mjs`，2项通过。
- 规划关联：40个 Story 检查通过；架构检查单元测试17项通过。
- `git diff --check`通过。

Windows工具链当前未安装`rustfmt`组件，因此本轮不能执行`cargo fmt --check`；未擅自安装。unsupported、rejected、unknown/断连、旧 generation 隔离以及非实现者独立复核仍是本 Change 的未完成门禁，当前不得 Archive。
