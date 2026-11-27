# agent-desktop 可信交付与输入来源 Delta Spec

## Requirement: 新候选来源与固定范围

系统 MUST 固定新上游 revision、独立补丁/源码/锁文件/样本哈希；MUST 继承 CU-S4 的全部 15 个必做样本，不得复用已 Rejected 的 CU-S4/S5 来源证明或缩小物理动作范围。

### Scenario: 来源隔离

- **GIVEN** CU-S4/S5 已 Rejected，且新候选 manifest 固定 commit 与样本
- **WHEN** 准备新候选源码
- **THEN** 旧来源与证据哈希不变，新证据具有独立 provenance；缺项拒绝派发

## Requirement: 最终副作用交付身份

系统 MUST 为每个固定动作证明冻结原生对象延续至最终副作用交付；无法证明的物理键鼠/focus 动作 MUST `unsupported/not_delivered`，且若属于固定必做动作，候选整体 MUST Rejected。

### Scenario: 同窗元素替换与窗口重建

- **GIVEN** snapshot 保留目标 A，fixture 将其替换为同属性 B 或重建窗口
- **WHEN** 尝试受控机制动作
- **THEN** B 与诱饵零误投递；没有最终对象证明时拒绝，不能以事后 Observe 补救

### Scenario: 物理动作无法绑定目标

- **GIVEN** 文本输入或点击的终端使用全局物理输入
- **WHEN** 无法证明 OS 最终交付仍受冻结对象约束
- **THEN** 固定样本判未通过，候选淘汰，不以语义 Click 子集代替完整验收

## Requirement: 可信输入归属与失效冻结

Host MUST 由独立、可验证的来源区分真实用户、当前 Worker 和其他注入；标记值、注入标志、时间相关及单一钩子存活均不得作为身份认证。未知事件或观察器失效 MUST 冻结下一派发。

### Scenario: 其他进程伪造标记

- **GIVEN** 独立进程发送与当前 Worker 相同的事件元数据
- **WHEN** Host 分类输入
- **THEN** 该事件不能归为当前 Worker；来源不可证时递增 generation 并冻结

### Scenario: 观察器失效

- **GIVEN** 观察线程存活但钩子失效，或桌面/会话/权限变化
- **WHEN** Supervisor 评估下一动作
- **THEN** `observer_ready=false`，零新动作帧 flush

## Requirement: 分阶段授权和期限

阶段 0/1 仅运行隔离只读或自建 fixture；双平台机制通过并修订 AD-CU-10 前不得执行真实应用动作。2026-11-23 到期仍缺证明时 MUST Rejected；产品接线需要后继 Accepted ADR 与独立 Story。
