# CU-S5 v2 截止日前门禁审计（2026-11-09）

性质：AD-CU-08 截止日 2026-11-11 前的中期审计；不是独立 Verification Goal，不改变 ADR Proposed 状态。

| 验收 | 当前状态 | 依据与缺口 |
|---|---|---|
| V2-01 来源冻结 | 部分完成 | 上游 revision、源码树与补丁集哈希复核稳定；v2 补丁仍不存在，尚无最终锁文件/构建制品 manifest。见[来源门禁](v2-source-gate-recheck-2026-11-09.md)。 |
| V2-02 最终交付身份 | 未满足 | 固定源码动作时重新解析限定引用，snapshot 不保留可跨动作交付的原生对象；Windows 同窗替换已有重绑定反例，完整 HWND 复用与 macOS AX 替换未证明。见[来源门禁](v2-source-gate-recheck-2026-11-09.md)与[CU-S4 HWND 搜索](../../story-CU-S4/evidence/windows-hwnd-reuse-bounded-probe-2026-11-05.md)。 |
| V2-03 输入归属与抢占 | 未满足 | 独立进程可伪造相同标记；低级钩子卸载后线程仍存活并漏报；Raw Input 能收到合成输入。没有当前 Worker 的不可伪造归属、持续健康和 macOS 对照。见[伪造标记样本](windows-raw-input-forged-tag-2026-11-06.md)与[CU-S6 输入证据](../../story-CU-S6/evidence/README.md)。 |
| V2-04 派发关闭 | 满足当前阶段 | 源码门禁输出 `native_dispatch_admitted=false`；没有授权原生动作或产品接线。 |
| V2-05 固定样本/独立验证 | 未执行 | 前置 V2-02/03 未通过，双平台固定应用、故障与分发样本及独立 Verification Goal 不得越门运行。当前会话没有 macOS 原生环境，记 `environment_unavailable`。 |

## 阶段判定

`source_gate.py` 于 2026-11-09 复跑，退出码 0，`identity_gate_passed=false`、`input_gate_passed=false`、`native_dispatch_admitted=false`。退出码仅说明探针成功运行。现有 `agent-desktop` v2 候选不能进入隔离原生动作阶段，更不能成为 Windows 产品第二执行栈。按 AD-CU-08，若 2026-11-11 截止前仍没有同一补丁集的双平台机制证据，须以 Rejected 结束候选；不得延长期限或缩小固定样本。
