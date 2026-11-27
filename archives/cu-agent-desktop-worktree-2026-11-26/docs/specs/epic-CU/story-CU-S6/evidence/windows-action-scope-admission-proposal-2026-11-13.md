# Windows CUA 动作作用域准入提案（2026-11-13）

## 依据

- Accepted AD-CU-05 允许 Agent 传入 SDK `scope=desktop`，产品 Worker 在此分支不注入 PID/window ID。Windows 的 AD-CU-09 条件 1 则要求动作交付前后验证可信窗口身份；两者目前没有可证明的衔接。
- [SDK 字段清单](windows-sdk-target-binding-inventory-2026-11-13.json)显示 `click`、`press_key`、`type_text` 支持 PID/window ID 和 scope；`double_click`、`bring_to_front` 支持 PID/window ID；`launch_app` 不支持这些目标字段。字段存在不证明最终交付受窗口对象约束。
- 既有 [macOS 跨 Space 样本](../../../../../apps/desktop/evidence/cu-s2-cross-space-20260917/result.json)确实使用 `launch_app`，故不能把它从现有产品契约或历史验证中抹去。CU-S6 Windows 固定样本要求记事本和文件资源管理器，但没有要求必须由 CUA 动作启动这些 fixture。

## 拟定 Windows 专属边界

| 动作类型 | Windows 候选处理 | 准入仍需证明 |
|---|---|---|
| SDK schema 支持 PID/window ID 的窗口动作，且请求不含 `scope=desktop` | 宿主提供可信目标；Worker 注入目标；任一目标、代际、完整性或输入观察检查失效就拒绝 | SDK 最终副作用确实只投递给冻结的同一窗口对象，且变化时零新增派发 |
| 任意带 `scope=desktop` 的动作 | Windows 产品 Apply 候选中拒绝，返回明确 `unsupported`；macOS 现有透传语义不变 | 若以后要放行，须另立目标/输入桌面安全语义和原生交付证据，再更新架构与验收 |
| `launch_app` 等没有窗口目标字段的动作 | 不计入“可信窗口动作”通过范围；Windows CUA 产品 Apply 候选中暂拒绝。测试应用由独立 fixture 准备，并单独记录准备过程 | 后续若要支持应用启动，须定义可验证的应用身份、授权边界和启动后目标接管语义，再独立验证 |

这是 **待审准入方案**，不是 Accepted 产品规则，也不授权修改现有协议或 Worker。`unsupported` 的准确错误映射由后续产品 Apply Story 设计；不能把它伪装成 SDK 调用失败或成功。Window 动作本身仍缺最终交付点的身份绑定证据，故此方案即使被采纳，也不能单独满足 WIN-CUA-01。

固定样本不缩减：仍需在普通权限记事本与文件资源管理器上分别验证完整任务、动作后 Observe、取消、用户抢占和清理；高完整性拒绝与 macOS 等价故障样本继续保留。fixture 预先打开应用只解决样本准备，不能作为 Windows `launch_app` 产品能力通过的证据；若 MVP 用例要求由 Agent 启动应用，该能力保持未验收并阻断相应产品范围。

实施前必须先把 Windows 例外写入正式 Architecture Decision，核对与 AD-CU-05 通用透传条款的关系，再建立产品 Apply Story/OpenSpec。CU-S6 Spike 不直接改协议、Gateway、Worker 或 macOS 行为。
