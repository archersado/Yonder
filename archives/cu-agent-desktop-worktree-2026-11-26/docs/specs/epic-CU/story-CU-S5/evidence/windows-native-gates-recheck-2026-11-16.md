# Windows 原生双门槛复核（2026-11-16）

## 范围与来源

在 Windows 会话 1 中经 Windows PowerShell 5.1 运行隔离探针。WSL 仅负责启动和读取输出。测试只使用自建窗口、固定 `F24` 抬键、只读 UIA 解析与观察器故障注入；未运行 `execute_by_ref`，未向真实任务或产品 Gateway 派发动作。当前分支 `story/cu-s5-agent-desktop-v2-spike`，仓库 HEAD `0c1ef7ec3687d1267ded5b62d676f4d1f9bc8be6`，隔离上游目录 `HEAD=d3dc190afbf34cd2377252398ddd5c30efbd093a`。该 HEAD 查询不等于补丁树完整性校验，完整来源见[既有来源复核](v2-source-gate-recheck-2026-11-16.md)。

| 对象 | SHA-256 |
|---|---|
| `input-visibility/target/debug/yonder-agent-desktop-v2-input-visibility.exe` | `a10471ac920f8c309f1ab6a8fc7bdb9cd49dc58ff6b14d7bf09862a9629cf3bb` |
| `input-visibility/Cargo.lock` | `39db0a8c2ecbc0f76aab1db4ef898ea3cf6b63863cda5ca375651d9c3af14717` |
| `native-hwnd-reuse-probe.exe` | `9dedbc60b6ff41512e03f2b47c5a9e650bbe179b15fa2c236be526458ea569de` |
| `native-input-observer-probe.exe` | `2305ec99bc03f46578cf73bc5e082c01146bebadb76b78c85e6c33c3ff3c8db7` |
| `native-input-injector-probe.exe` | `3708a0cbbd3b4e3e5806f04da7d97349c4a9d9ca9a1c4038b125ed2c7219a432` |
| 本轮编译的 `windows_stale_ref-a03f271b26ce2f69.exe` | `301f30cc2febdeab78eb76eee7990abbfd6bf313537ec0d3c278b9811ef88c06` |

## 身份连续性

原生 `native-hwnd-reuse-probe.exe` 退出码 0，输出：

```json
{"creates_after":1,"creates_before":1,"destroys_after":1,"destroys_before":0,"marker_observed":true,"platform":"windows","replacements":512,"reuse_observed":false,"same_host_fields":false,"schema_version":"yonder-agent-desktop-hwnd-reuse-probe/v1","slot_reused_with_changed_handle":true,"window_generation_proven":false,"window_id_sha256":"a55265144337e7e233b3c17e0ca0559711f2c420d9357cddc6ee53afb3a7d79d"}
```

`cargo.exe test --manifest-path D:\workspace\yonder\spikes\agent-desktop-driver\Cargo.toml --test windows_stale_ref --locked --offline -- --exact old_ref_is_rejected_after_fixture_rebuild_without_action --nocapture` 退出码 0，1 个测试通过；关键原生输出：

```text
identity02_read_only button_replaced=true window_generation_unchanged=true old_element_rebound=true retained_read_ok=false retained_error_code=Some("StaleRef")
identity02_read_only old_hwnd_reused=false generation_changed=true old_ref_rejected=true retained_handle_stale=true
```

同窗按钮替换后，旧限定引用重新解析能绑定同谓词的新按钮；保留的旧句柄只读访问返回 `StaleRef`。整窗重建后旧引用被拒绝。512 次窗口重建未命中完整 HWND 复用，因此无法证明完整复用下的代际隔离。**没有执行最终 UIA/AX 副作用交付**，不能把只读重绑定当作已发生误投递，也不能据此通过 V2-02。

## 输入归属与观察器健康

原生 `yonder-agent-desktop-v2-input-visibility.exe` 退出码 0，输出：

```json
{"schema_version":"yonder-v2-input-visibility/v1","result":"observed","current_sent_count":10,"other_sent_count":10,"focus_lost":false,"f24_keyup_messages":20,"raw_input_messages":20,"raw_read_errors":0,"raw_keyboard_messages":20,"f24_raw_messages":20,"f24_raw_null_device":20,"f24_raw_tag_match":20,"admission_ready":false}
```

自建窗口前台有效，当前进程与独立子进程各发送 10 次 `F24` 抬键，20 次 Raw Input 均带相同可由发送方设置的标记。该结果复现[原伪造标记诊断](windows-raw-input-forged-tag-2026-11-06.md)：仅靠 Raw Input 和 `dwExtraInfo` 无法认证当前 Worker。

`native-input-observer-probe.exe 1000 --detach-observer` 退出码 0；卸载钩子后独立进程成功注入，而消息线程仍存活，未观察到该注入：

```json
{"admission_ready":false,"detached_injection_observed":false,"detached_injection_sent":true,"diagnostic_thread_running_after":true,"diagnostic_thread_running_before":true,"driver_attribution_proven":false,"fault_detected":false,"fault_injected":false,"generation_non_decreasing":true,"hook_health_proven":false,"hooks_detached_for_diagnostic":true,"human_input_sample_proven":false,"live_thread_before_fault":true,"platform":"windows","schema_version":"yonder-agent-desktop-input-observer-probe/v1","thread_exit_marked_lost":false,"thread_or_desktop_lost":false,"unknown_injected_events_observed":0,"user_events_observed":0}
```

`native-input-observer-probe.exe 1000 --stop-observer` 退出码 0；显式终止消息线程可以检测：

```json
{"admission_ready":false,"detached_injection_observed":false,"detached_injection_sent":false,"diagnostic_thread_running_after":false,"diagnostic_thread_running_before":true,"driver_attribution_proven":false,"fault_detected":true,"fault_injected":true,"generation_non_decreasing":true,"hook_health_proven":false,"hooks_detached_for_diagnostic":false,"human_input_sample_proven":false,"live_thread_before_fault":true,"platform":"windows","schema_version":"yonder-agent-desktop-input-observer-probe/v1","thread_exit_marked_lost":true,"thread_or_desktop_lost":true,"unknown_injected_events_observed":0,"user_events_observed":0}
```

显式线程退出可检出，钩子卸载而线程存活仍会漏报。本探针主动卸载，不是系统超时静默卸载的直接复现；但足以反证“线程存活即钩子健康”。这些样本没有覆盖真实用户输入、所有注入方式或 macOS，不能通过 V2-03。

## 判定

Windows 原生复核维持 `identity_gate_passed=false`、`input_gate_passed=false`、`native_dispatch_admitted=false`。现有固定 v2 候选仍按 [AD-CU-08](../../../../../_bmad-output/planning-artifacts/architecture/architecture-Yonder-2026-09-09/AD-CU-08-AGENT-DESKTOP-V2-DELIVERY-PROOF.md) Rejected；本次没有改变原截止日、独立 Verification Goal 或产品接线。要改变判定，需要新机制先证明动作最终交付对象与不可伪造输入归属，并在同一候选补丁集上完成双平台固定样本。
