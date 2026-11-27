# CU-S7 固定新上游来源与只读缺口基线（2026-11-17）

## 来源

从公开 `https://github.com/vercel-labs/agent-desktop.git` 克隆到独立 Linux 临时目录，`git checkout --detach 8ffecc1d3d088727f8d84baf4dde0224aab2e8ad`。`HEAD` 为该完整 commit，Git tree OID 为 `0882a3817b4c0a92af9439fa53ffb095fd5ffeb3`，工作区干净，`Cargo.lock` SHA-256 为 `c7368b28d7a30487555f3ba10589f4624e2e405cb088f17a796b6ad519d777dc`。CU-S7 样本定义 SHA-256 为 `abf3851ab191e6e0af26f027a2c1bb4f85295a14ef1f56f4955fe2789f9eeb95`。来源记录见 [manifest](../../../../../spikes/agent-desktop-trusted-delivery/source-manifest.json)；当前没有新补丁、Windows/macOS 构建或制品哈希。

## 运行与结果

运行 `python3 spikes/agent-desktop-trusted-delivery/source_gate.py /tmp/yonder-agent-desktop-cu-s7-8ffecc1d --check`，退出码 **2**（门槛关闭的预期结果）。输出 `source_provenance_verified=true`、`inspection_scope=known_call_sites_only`、`delivery_mechanism_proven=false`、`input_attribution_proven=false`、`native_dispatch_admitted=false`、`decision=unmodified_upstream_not_admitted`。

| 平台或层 | 已知调用点观察 | 对门槛的意义 |
|---|---|---|
| Core | `ref_action/mod.rs` 在动作路径重新 `resolve_saved_ref`，`ref_action_wait.rs` 有 `resolves_again`，`ref_action_single.rs` 丢弃 landing handle | 当前未形成从 snapshot 保留对象到最终交付的证明。 |
| Windows | `actions/dispatch.rs` 的 `TypeText` 进入物理键盘，终端为 `synthesize_text`/`SendInput`；空句柄 `PressKey` 仍有全局 fallback | 固定文本样本不能靠语义 Click 子集完成；当前物理路径没有可验证的最终对象约束。 |
| Windows | 三个已知 `SendInput` 文件：键盘、鼠标和 shell surface，均保留 `dwExtraInfo: 0` | 没有当前 attempt/Worker 归属。即使日后改标记，既有[伪造实测](../../story-CU-S5/evidence/windows-raw-input-forged-tag-2026-11-06.md)说明标记本身不认证来源。 |
| macOS | headed TypeText 和 PressKey 使用物理键盘；已知 5 个 HID post 文件及 1 个 `post_to_pid` 文件没有看到可信来源字段 | macOS 也需证明物理交付目标与输入归属，不能仅依赖 AX 语义分支。 |

这只是**已知调用点**的只读源码门禁，不是完整终端图、安全证明、双平台原生测试或新机制补丁。源码门禁对未修改上游的拒绝不等于整个 CU-S7 新机制已被否定；后续如无可验证的物理最终目标约束，应按 [AD-CU-10](../../../../../_bmad-output/planning-artifacts/architecture/architecture-Yonder-2026-09-09/AD-CU-10-AGENT-DESKTOP-TRUSTED-DELIVERY-SPIKE.md) 的淘汰规则停止，不得用修改布尔输出替代机制。
