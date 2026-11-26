# Q5 独立验证摘要

- `ref=13` — `verified`
  - 引用：`apps/desktop/evidence/ag-s6-agent-registration-windows-20261101/native-agent-registration-result.json:2-9,56-74 (result) @ 3643a0e`；`apps/desktop/evidence/bu-s2-windows-20261025/result.json:2-34 (result) @ 3643a0e`；`apps/desktop/evidence/ds-s1-windows-20261101/native-bua-presentation-latency-result.json:2-72 (result) @ 3643a0e`
  - 三份产品级 Windows 证据覆盖 Agent 管理、BUA 任务链和 BUA 呈现，均记录 `cua_executed=false`。
- `ref=14` — `verified`
  - 引用：`spikes/voice-input/evidence/windows-20261102/explicit-capture-retest-result.json:2-28 (result) @ 3643a0e`
  - 隔离探针打开麦克风，但无 partial/final 转写，优雅停止超时，`passed=false`，且标记为 unpackaged probe。
