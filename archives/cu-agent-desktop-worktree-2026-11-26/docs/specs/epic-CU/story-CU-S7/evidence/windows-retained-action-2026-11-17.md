# Windows 固定上游保留对象动作样本（2026-11-17）

## 固定来源与方法

从 `vercel-labs/agent-desktop@8ffecc1d3d088727f8d84baf4dde0224aab2e8ad` 的 Git archive 复制未修改源码到忽略目录 `spikes/agent-desktop-trusted-delivery/target/upstream`。原始 Git tree 为 `0882a3817b4c0a92af9439fa53ffb095fd5ffeb3`，上游 Cargo.lock SHA-256 为 `c7368b28d7a30487555f3ba10589f4624e2e405cb088f17a796b6ad519d777dc`。独立 [Rust 探针](../../../../../spikes/agent-desktop-trusted-delivery/native-probe/tests/windows_retained_action.rs)通过 path dependency 调用该源码的 Windows Adapter；测试源码 SHA-256 `ca2ddf76e8ae20eb9d4748ac039985864a81ca49f1bf93fbd6ff5b1fa929c216`，独立锁文件 SHA-256 `42c971baf2f3b30dbae7d1bb8fd226226719e30bff0d76a2dc838d6a798e872f`。

自建 [WinForms fixture](../../../../../spikes/agent-desktop-trusted-delivery/fixtures/retained-windows.ps1) SHA-256 `5528f8e603f1be0674de5945f8d77143d94847b9feba017d934df2eab25f10f6`。它在独立进程创建两个无敏感按钮窗口，目标按钮的同窗替换保留 AutomationId，并把点击计数重置到 1。测试先从 snapshot/ref 解析并**保留旧 NativeHandle**，对旧按钮执行一次 `Action::Click` 验证基线确实可达；再替换按钮，分别检查旧 ref 是否重解析、保留句柄动作结果及目标/诱饵点击计数。所有动作仅触达自建 fixture。

命令：`cargo.exe test --offline --locked --manifest-path D:\workspace\yonder\spikes\agent-desktop-trusted-delivery\native-probe\Cargo.toml --test windows_retained_action -- --nocapture`。工具链：`cargo 1.99.1 (5f94df478 2026-08-27)`、`rustc 1.99.1 (58cf8f9c3 2026-10-13)`。测试二进制 SHA-256 `36ee2b9e97f12b35b3cb7536555a04fdf43910629694722eb4e6b394282247a4`。

## 原生结果

退出码 0，1 个测试通过：

```text
retained_action_baseline_ok=true baseline_count=2
retained_action_result=error_ActionFailed old_ref_rebound=true target_count=1 decoy_count=1
test retained_handle_does_not_invoke_same_id_replacement ... ok
```

旧按钮基线点击生效。替换后，**保留的旧 NativeHandle 没有点击新按钮**；Adapter 返回 `ActionFailed`，目标和诱饵计数都停留在 1。与此同时，旧 ref 重新解析成功，说明上层若重新落点，仍可能指向替代按钮。此样本只证明该 fixture 的保留对象动作会安全失败，不能证明当前 `ref_action` 完整链路已经保留同一对象。

## 门禁解释

Windows 的一个语义 Click 路径出现了可用的局部机制：冻结并保留原生对象，替换后拒绝动作。要进入候选补丁，必须让 snapshot/ref 到最终副作用始终携带同一对象，并逐终端排除重解析、自动重试及物理回退；还须证明完整 HWND 复用、不同控件类型、Worker 隔离与故障。物理 TypeText/PressKey 仍使用全局输入流；[焦点切换诊断](windows-focus-delivery-2026-11-17.md)已经证伪只靠预检锁定最终元素。输入来源问题也没有因本测试解决。因此 AD-CU-10 仍为 Proposed，原生派发关闭，S7-02/03 未通过。
