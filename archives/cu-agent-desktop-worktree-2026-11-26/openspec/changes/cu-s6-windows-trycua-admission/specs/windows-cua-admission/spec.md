# Windows CUA 产品准入增量

## Requirement：未验证时保持关闭

在 AD-CU-09 接受且独立 Verification Goal 通过前，Windows 产品 CUA Capability MUST 保持 `dependency_missing`，`computer.step` MUST NOT 进入原生 Worker。只读探针 MUST NOT 派发输入或接入 Gateway。

### Scenario：准入探针只得到候选

- **GIVEN** Windows 前台窗口满足只读基础条件
- **WHEN** CU-S6 探针输出 `target_candidate=true`
- **THEN** `admission_ready=false`，产品 `computer.step` 仍返回依赖缺失，且没有原生动作

## Requirement：目标与输入门禁

候选实现 MUST 以宿主可信来源冻结目标窗口和进程实例，拒绝目标漂移与权限不符。候选实现 MUST 对真实用户输入、其他注入、当前 Worker 输入以及 observer 故障给出保守且可复核的分类；未知情况 MUST 阻止下一派发。

### Scenario：观察器失效

- **GIVEN** 当前任务准备下一次桌面动作
- **WHEN** 独立观察器丢失或无法证明输入归属
- **THEN** 当前动作拒绝，下一派发冻结，任务不自动重试

### Scenario：无窗口目标的动作不计作窗口准入证据

- **GIVEN** Windows 记事本或文件资源管理器 fixture 已由独立测试准备
- **WHEN** CU-S6 复核窗口绑定动作、`scope=desktop` 或 `launch_app` 的证据
- **THEN** fixture 准备不计为 `launch_app` 通过，`scope=desktop` 不凭前台候选判为已绑定可信窗口，未验证动作不得使 Windows 产品 CUA 准入

## Requirement：双平台验证

Windows/macOS MUST 按 CU-S6 的固定语义验证目标、用户抢占、取消、Observe、故障、清理与分发。缺任一平台原生证据 MUST NOT 使 AD-CU-09 转为 Accepted。

### Scenario：缺 macOS 原生证据

- **GIVEN** Windows 样本已完成而 macOS 原生环境不可用
- **WHEN** 独立 Verification Goal 复核 AD-CU-09
- **THEN** macOS 记为 `environment_unavailable`，ADR 不得 Accepted，Windows 产品 CUA 维持关闭
