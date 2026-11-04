---
name: Yonder
type: architecture-spine
status: draft
updated: 2026-09-09
paradigm: 模块化单体、六边形端口/适配器、受监管执行进程
companions: [DEVELOPMENT-AND-CHANGE-MODE.md]
---

# Yonder 架构围栏

研发规划依据 [AD-DEV-01](AD-DEV-01-MODULE-EPICS.md)：技术模块 Epic 目录 → Story 产品需求/架构设计/视觉交互设计 → OpenSpec Proposal → 实现 → 独立验证 → Archive。规划入口为 `docs/specs/README.md`，月份仅作里程碑。

## 产品边界

2026-09-28 按 Accepted [AD-TM-21](AD-TM-21-PLAN-EXECUTION-STATE-AND-SCHEMA-REPAIR.md) 统一计划执行状态与启动修复：Jev 在首个 Driver 动作前交回时，任务仍须原子进入 `running` 并写入事件/Outbox/下一意图；标称 v20 且三张审计业务表全部缺失时只允许确定性建空表，部分缺失拒绝启动。

2026-09-21 按 Accepted [AD-EX-01](AD-EX-01-BOUNDED-FAST-BRAIN.md) 修正系统边界：Yonder 可在 CUA/BUA/Document/Command Driver 之上运行有界 Jev 快脑决策循环；外部慢脑仍负责首次计划和需要时的 replan，所有慢脑请求继续进入既有 Agent Gateway。Jev 接入路线另由 Proposed [AD-EX-02](AD-EX-02-JEV-INTEGRATION-ROUTE.md) 验证；技术门禁未通过前不修改运行时代码或开放产品能力。2026-09-22 Proposed [AD-EX-04](AD-EX-04-BOUNDED-ACTION-RECIPE.md) 仅记录类型化动作配方优化候选，当前基线仍是 Jev 每步决策。

Yonder 是 Windows/macOS 上轻量常驻的 Agent Tool，提供本地系统操作、用户操作感知和个人上下文采集。它可被桌面 Agent、Agent CLI 或外部云端 Agent 驱动；不是通用 Agent、首次计划/语义 replan 的慢脑规划器，也不是云端服务。仅 AD-EX-01 定义的有界 Jev 快脑模型循环可以内置。BUA 直接复用 ego-lite Browser Task Space，Yonder 不复制该模型。

## 模块与依赖

```text
React 桌宠/UI ──> Tauri 组合根
                        │
CLI/MCP ──Local IPC──> Agent Gateway <──WSS── 外部云端平台
                        │
                   Application ──> Domain
                        ▲ ports
 Adapters: CUA / ego-lite BUA / Command / File / Document / Context
```

最小 Cargo Workspace：`apps/desktop`、`apps/yonder-cli`、`crates/domain`、`crates/application`、`crates/adapters`、`crates/protocol`。

依赖只能是 desktop→adapters/application，adapters→application/protocol，application→domain/protocol，CLI→protocol。Domain 无技术依赖；Application 不引用具体 Adapter；Adapter 不互调；React 不拥有核心状态。CI 检查 Cargo 图、前端 import 和协议生成。

## Agent Gateway

- 本地 Agent 经 MCP stdio 或 CLI，通过共享 Rust IPC Client 接入；IPC 使用 `interprocess 2.x`、Tokio、版本化 JSON-RPC，映射 Unix Domain Socket/Windows Named Pipe，不开放本地 TCP。
- Yonder 主动建立单一 WSS 连接云端，不开放公网入口、端口映射或 P2P。断线按 `last_sequence` 补传 Outbox，且不影响本地能力。
- 本地与云端请求统一为 `AgentRequest + AuthContext`。Rust 协议类型生成 JSON Schema 和 TypeScript；hello 协商版本与 capabilities。
- 外部慢脑的初始计划与 replan 必须沿用本 Gateway 入站并绑定归属 Agent、任务和计划版本，接入边界见 Accepted [AD-AG-07](AD-AG-07-SLOW-BRAIN-GATEWAY-INGRESS.md)。快脑交回的 Observe/失败摘要经任务事件与 Outbox 由同一 Gateway 交付；Jev 不直连慢脑，也不建立第二条 Agent 会话。
- 2026-10-10 按 Accepted [AD-AG-11](AD-AG-11-AGENT-REPLY-PRESENTATION.md)，显式请求回复的圈选输入可在同一 AgentSession 上接收有界 `agent.reply` 流；input accepted 与 answer completed 分离。回复正文只驻当前运行时与圈选卡内存，不进入任务事件、Outbox、SQLite、日志或索引，也不为恢复另建通道。
- IPC 限当前 OS 用户，设备凭据进入系统 Credential Store。MVP 不做细粒度授权；支付、发送、删除、安装、提权仍需确认。

## 任务、状态与恢复

2026-10-16 按 Accepted [AD-TM-25](AD-TM-25-TASK-IO-AND-DELIVERY-CONTRACT.md)，协议 1.52 为新任务增加有界输入摘要、预期输出与完成交付摘要；摘要不替代 Observe、目标核验或用户确认。File/Document 只有在可信能力动作成功并 Observe 有效后，才由 Application 生成任务绑定 opaque 引用并进入不可变产物清单；Agent、UI 与 Driver 不得自报路径或完整输出。

2026-09-29 按 Accepted [AD-TM-23](AD-TM-23-EVENT-DRIVEN-EXECUTION-RUNTIME.md)，正式废除“SQLite 是当前状态唯一事实源、每步同步事务后推进”。活动任务由 Application 单一有界 `ExecutionRuntime` 事件循环拥有并推进；SQLite、事件表与 Outbox 是异步事后投影和重启检查点，落盘批次内部仍保持原子一致。迁移期间同一任务只允许一个可写状态所有者。

2026-10-07 按 Accepted [AD-TM-24](AD-TM-24-GOAL-VERIFICATION-GATE.md)，动作回执、步骤效果已 Observe 与用户目标达成是三个独立事实。计划片段耗尽后只进入等待目标核验；归属慢脑必须基于最新 Observation 经同一 Gateway 提交序号绑定的 achieved/not-achieved 核验，`task.complete` 仅接受最新且未被后续事件失效的 achieved 核验。活动核验由 ExecutionRuntime 持有并异步投影，不能以 SQLite 同步写入阻塞执行链。

2026-10-08 按 Accepted [AD-EX-05](AD-EX-05-FAST-BRAIN-STEP-VERIFICATION.md)，Driver 动作后 Observe 的结构事实成立但不足以证明当前步骤语义时，Application 可让 Jev 快脑基于本轮有界脱敏观察摘要判断 `complete / incomplete / uncertain`。只有高置信 complete 才推进槽位；其他结论安全交回慢脑。该步骤核验不替代 AD-TM-24 规定的归属慢脑最终目标核验。

2026-10-09 按 Accepted [AD-EX-06](AD-EX-06-EXECUTION-EXPERIENCE-RECALL.md)，Yonder 可把“动作后 Observe 成功且归属慢脑最终核验 achieved”的稳定非敏感策略投影为已验证执行经验。handback 唤醒慢脑前做一次有界精确召回，提示仍须结合 `task.get`/`task.events` 新鲜事实重新规划；召回不重放旧动作，不保存坐标、元素索引、正文或 transcript，失败时不得阻塞 replan。

- 2026-09-28 按 Accepted [AD-DS-05](AD-DS-05-NEWEST-TASK-PAGINATION.md)，任务空间以协议 1.32 请求 SQLite 按创建时间与任务 ID 倒序稳定分页；历史未知时间不伪造，前端不维护置顶副本。

- Execution Session 是 Yonder 内部执行实体；ego-lite Task Space 是 BUA 外部实体；两者映射为统一 Task Status。
- 活动任务以内存 `ExecutionRuntime` 快照为唯一当前事实源；非活动历史与重启恢复以 SQLite checkpoint 为持久事实。SQLite 配合追加事件日志与同事务 Outbox 异步投影，不采用完整 Event Sourcing。每任务逻辑 sequence 严格递增，checkpoint 只能连续前进。
- 持久化状态、步骤、结果、错误、等待原因、恢复信息和外部引用；句柄、连接、窗口对象及订阅仅驻内存。
- 重启后 running 转 interrupted；重新 Observe 后由外部 Agent 决定继续、跳过或局部 replan，禁止自动重试副作用未知动作。
- 提供 task.get、task.events(after_sequence)、CLI status/watch、MCP 查询/长轮询与云端事件推送。
- 每一步后增量 Observe；窗口切换、导航、目标丢失时完整 Observe。Yonder 可在外部计划片段内用 Jev 选择下一受支持操作与目标并校验预期条件；超出计划或需语义 replan 时交回经 Gateway 接入的外部 Agent。
- CUA 使用唯一前台租约；按 Accepted AD-CU-07，普通键鼠输入不自动暂停，用户从与圈选工具条同样位于屏幕顶部居中的 Yonder 控制条显式点击“接管电脑”后，宿主在动作完成并 Observe 的安全边界暂停。BUA MVP 单并发。后台读取可并行，同一文件禁止并发写。

2026-09-18 按 Accepted [AD-TM-10](AD-TM-10-AGENT-WAIT-FOR-USER.md) 增加协议 1.17 等待用户提交：仅归属 Agent 在已 Observe 并推进的安全步骤边界写入 `waiting-for-user`，等待原因、事件与 Outbox 同事务，提交后释放准入资源；不提供自动 Resume。

2026-09-18 按 Accepted [AD-TM-11](AD-TM-11-AGENT-FAIL-TERMINATION.md) 增加协议 1.18 失败终结：仅归属 Agent 可把最新已 Observe 为动作失败并推进至 stopped 的 Desktop 任务提交为 `failed`；unknown、动作成功、pending control 或未停止均拒绝。失败依据复用既有 attempt 事实，不新增自由文本或持久化字段；状态、事件与 Outbox 原子提交后释放资源。

2026-09-18 Proposed [AD-TM-12](AD-TM-12-RESUME-INPUT-ASSOCIATION.md) 补充多任务恢复输入关联门禁：会话输入不是任务输入，恢复前必须由用户明确选择任务冻结关联，再由 Agent 新鲜 Observe 后显式请求恢复；不得以最近任务、语音或当前桌面猜测对象。RC-S1 与 AG-S5 门禁通过前不实施。

2026-09-18 Proposed [AD-DS-04](AD-DS-04-MASCOT-GENERATION-CONTRACT.md) 定义用户自定义形象的生成边界：Yonder 固定九个状态动画契约与本地校验，Hatch Pet 式 Agent/Skill 仅生成并质检素材包；用户确认前不外发参考图，桌宠不内置模型、密钥或生成 Runtime。

## 执行能力

### 有界执行快脑

AD-EX-01 允许 Application 在四类既有执行 Adapter 之上持有有界决策循环：外部 Agent 经 Gateway 给出初始计划，Jev 基于最新 Observe 的可信候选选择操作/目标，既有权限/租约/确认/Driver 派发后强制 Observe；片段内可连续执行，偏离或缺参由归属 Agent 经 Gateway 提交 replan。内部连续步骤须有独立可信来源并保留归属 Agent，不伪造 Agent Gateway 会话；最终任务完成/失败仍由归属 Agent 提交。Jev 不生成自由命令、文档正文或新权限，不拥有任务状态。接入形式与质量仍受 AD-EX-02 双平台 Spike 门禁约束。

Proposed [AD-EX-04](AD-EX-04-BOUNDED-ACTION-RECIPE.md) 只作为后续数据对照候选：慢脑可预提交类型化有序动作、目标谓词和 guard，Application 逐步解释并在 guard 失败时才调用 Jev 修复。该路线不是代码或通用 DSL，Driver 不解释配方，每个实际动作后仍强制 Observe；未按预设门槛证明优于每步 Jev 基线前不实施。

Accepted [AD-EX-03](AD-EX-03-JEV-CONFIG-INTERFACE.md) 单独允许实现最小 Jev 配置界面：Application 拥有非敏感配置模型并通过本机命令校验/保存，UI 不直接访问 Adapter、配置文件或任务状态；该配置不改变 AD-EX-02 的执行门禁，也不表示模型可用。

2026-09-14字段级联合设计见[AD-TM-08](AD-TM-08-EXECUTION-IDENTITY-AND-STOP.md)（Proposed）：执行身份、派发/冻结排序、停止确认、WorkRef失效与事务候选契约。尚未授权协议/迁移或产品接管；与Accepted AD-CU-02/03边界一致，未决门禁保留。

### CUA 与 BUA

2026-09-14MVP接管控制语义见Accepted AD-CU-02：冻结新增动作、等待当前步骤返回并Observe，结果已知且执行身份一致后确认步骤边界停止，再定位工作并满足Recording前置。超时/断连/观察失败保持unknown与占用，不自动重试。具体协议/字段仍待CU/TM联合设计，不以SDK关闭或进程退出代替控制确认。

2026-09-14任务体验补充（Accepted AD-TM-07产品边界）：名称由Agent创建并进入统一任务事实源；接管确认停止后按可信当前工作引用前置对应窗口/系统桌面/显示器，目标失效保持暂停、不模糊打开同名工作。名称协议/安全迁移与原生目标定位契约待联合定稿，不自动记录普通切屏。

2026-09-14用户变更（Accepted [AD-CU-01](AD-CU-01-SDK-ONLY-INTEGRATION.md)）：仅集成已选trycua SDK和匹配原生库，不附带上游CuaDriver.app；由Yonder监管的按需Node Worker加载SDK，权限与用户入口归属Yonder。监督/停止/原生动作和宿主权限责任链仍需独立验证，不使用SDK的上游可执行文件宿主作为产品前置。

2026-09-15首批受监管派发见 Accepted [AD-CU-04](AD-CU-04-SUPERVISED-DISPATCH-OBSERVE.md)：Application 从任务事实源取得完整 prepared attempt，CU Adapter 监管单次 SDK Worker，后台 AX 输入返回后强制 Observe；身份不符、超时、崩溃、断连、非法响应或观察失败均为 unknown 且不重试。首批不新增外部动作协议或任务持久化字段。

2026-09-16按 Accepted AD-TM-08 增加结果事务：schema8将 prepared attempt 原子转为 observed/unknown，同事务递增任务sequence、追加 `running→running` 事件及Outbox；结果不释放租约。协议1.5以可选 `attempt_result` 向Agent提供有界分类，旧版本剥离字段，不传输输入、窗口树、截图或完整Payload。

2026-09-16步骤边界停止增量：schema9仅允许当前observed attempt原子转stopped；暂停/接管提交paused，取消提交cancelled并保留数据。Permit在事务成功后才释放；unknown、旧身份或提交失败继续占用。外部控制协议、工作定位与Recording仍需后续规格。

CUA Driver 仍保持模型无关；Jev 快脑位于 Application 执行协调层，不嵌入 Driver。历史Qwen/trycua对照只保留证据；2026-09-30 Accepted [AD-CU-09](AD-CU-09-SKY-COMPUTER-USE-DRIVER.md)已把macOS产品切换为Codex Computer Use / Sky单栈，应用级AX transcript不持久化。2026-10-07 Accepted [AD-CU-10](AD-CU-10-EPHEMERAL-OBSERVED-ELEMENT-HANDLES.md)允许Worker把有界新鲜transcript与可操作句柄作为绑定`observation_ref`的临时Gateway响应交给归属慢脑；AX selectable row 同样属于可操作句柄，标签只从本行有界后代文本合成；坐标动作派发后的SDK错误仍必须进入唯一一次动作后Observe。transcript和标签不得进入SQLite、事件、Outbox、日志或顶部UI。Driver 由 Supervisor 按需启动；崩溃、超时、断连、Observe失败或无法证明副作用未发生时仍标记 unknown 并交由外部 Agent 决策。2026-10-09 按 AD-CU-12 修订，仅当非敏感元素激活动作正常返回、后置Observe有效且同一角色/标签目标明确保持原状态时，Worker可按新鲜索引追加一次受限恢复；坐标与敏感/一次性动作仍零重试。

2026-10-06按AD-CU-09修订，`launch_app`产生的可信应用绑定由Rust CUA Adapter的任务运行态外置持有；Node Worker和签名MCP Client无权成为跨步骤状态所有者。绑定只读注入同任务内部派发，Worker每步按规范bundle id重新解析窗口；进程重建保持绑定，任务会话结束或切换任务时清除，且不持久化、不进入外部协议。

2026-09-30 CUA 元素/视觉路由见 Accepted [AD-CU-08](AD-CU-08-AX-VISUAL-FALLBACK.md)：精确窗口 AX 元素优先；空树、目标多义或动作未确认时只补采同一窗口截图并交回归属慢脑，不重放动作、不截图常开、不切换 Driver。`UnknownObserved` 的临时视觉证据必须保留到 Gateway；失败步骤不能投影为完成。协议1.40允许通用桌面任务以封闭动作提交完整有界片段，顶部浮窗在首步前显示计划总数及当前附近的有界步骤列表；不得把受支持片段退化为逐个单步执行。

BUA Bridge 直接调用 ego-lite/ego-browser，保存 external_task_ref 并映射状态，不复制 Task Space。只有经 Yonder 调用才保证桌宠收到状态。由于 ego-lite 当前没有 Windows Runtime，Windows 首版 BUA 为 `capability_unavailable`；不得自动回退到 CUA 或另一套浏览器引擎。

### Command、File 与 Document

Command Executor 与 CUA 分离，默认结构化 program/args/cwd/env；Shell 必须显式启用。支持超时、取消、进程树终止、输出上限、最小环境及脱敏审计。

File Tools 提供打开、定位、元数据、列表、读、复制、移动、重命名、建目录、受控写入和移入回收站；路径绝对化、规范化并阻止穿越。

2026-09-25 按 Accepted [AD-FI-03](AD-FI-03-NATIVE-FILE-GRANT-ENTRY.md) 增加 macOS 原生文件授权入口：Task Space 只向 Tauri 提交任务和用途，路径必须来自命令内部的系统选择器；Application 绑定任务/Agent 后签发内存引用。协议 1.27 的 `task.file.grants` 只向归属 Agent 返回引用、用途和到期时间，不返回路径、授权根、身份、哈希或正文，也不开放文件副作用。Agent 撤权同步撤销引用；Windows 延后并保持 unavailable。

2026-09-26 按 Accepted [AD-FI-04](AD-FI-04-AGENT-FILE-EXECUTION.md) 在既有 Gateway 内增加受授权引用的 macOS 文件执行：协议 1.28 `task.file.execute` 不接收路径、授权根或确认字段，复用 TM-S7 启动事务与 FI File Port 复核。Gateway 传输正文硬限 48 KiB；大文件不截断、不分片，待后续独立路线。一次性引用在解析时消费，未知副作用不重试；Windows 继续 unavailable。

2026-09-26 按 Accepted [AD-DO-02](AD-DO-02-AGENT-DOCUMENT-GATEWAY.md) 增加受双文件授权约束的 macOS OOXML Gateway：`task.document.execute` 只允许 `read + create-new` 授权及唯一文本替换，默认另存且不接收路径/XML/覆盖标记。复用 TM-S7、FI-S1 与 Document Port 的身份、哈希、锁和原子提交；Windows 延期。

Document Port 不暴露 XML。OOXML Adapter 处理 docx/xlsx/pptx 的结构读取与局部修改，写请求携带 expected_hash，多操作原子提交。默认另存；覆盖须显式要求；临时写入并校验后原子替换。不得绕过 Office/WPS 文件锁；复杂排版、图表、宏、旧格式和宿主 UI 操作降级 CUA。Rust 进程内与按需 Node Worker 经 Spike 选出唯一实现，达到保真门槛时优先 Rust。

## Recording 与桌宠

Recording 仅手动开始，每设备最多一个。原始时间线不可变，派生版本化 CUA Trajectory；AX 目标优先、相对坐标兜底。输入标记 user、agent_cua 或 replay；只有 user 事件生成轨迹，避免递归录制。

桌宠导入声明式 ZIP，状态含 idle、listening、recording、thinking、executing、waiting_for_user、success、failed、paused。MVP 仅 PNG/WebP，禁止脚本和可执行内容；隔离解压并校验大小、尺寸、帧数和路径。

## 个人上下文

2026-09-14用户变更（Accepted AD-ST-01）：下述SQLCipher、附件加密与Credential Store要求延期至MVP之后；当前使用未加密SQLite，不以密钥接线阻断MVP。原始加密需求保留，事务、授权、隐私和日志约束继续有效。

- 当前窗口：Windows WinEvent Hooks/UI Automation；macOS NSWorkspace/AXObserver。只采元数据并由事件驱动。
- 浏览：BUA 复用 ego-lite 事件；日常记录由 Chrome/Edge 扩展经 Native Messaging Host 上报，不读取 History DB；隐私窗口排除。
- 文档：只处理明确授权或任务选择的文件，由实际活动触发；不全盘扫描。OOXML 复用 Document Adapter，文本/PDF 使用只读 Extractor；MVP 无 OCR。
- 操作序列：仅手动 Recording 采集。密码框、安全界面与排除应用始终忽略。

显式区域捕获见[AD-CX-01](AD-CX-01-EXPLICIT-REGION-CAPTURE.md)：只在用户启动“圈选提问”后建立短生命选择层与临时截图，未启动时不监听全局输入或截图。截图与问题不入日志、任务事件、Outbox或普通索引。Windows仅开放已有真实证据的96/192 DPI单显示器Preview；其他缩放、跨屏及未验证失败路径安全降级为无图确认。

2026-09-20圈选提交附件见Accepted [AD-CX-02](AD-CX-02-SESSION-INPUT-ATTACHMENT.md)：在同一已认证`AgentSession`内以有界分块暂存附件，`agent.input`只引用会话内附件标识；不发送本机路径、不扩大单帧、不持久化截图。隔离Spike与独立复核已通过，产品协议与确认卡发送仍须独立Change验证。

SQLite 存元数据并使用 FTS5；大内容存加密附件。Agent 只能经 Context Port 查询，默认返回摘要与引用。SQLite 使用 SQLCipher，附件文件级加密，主密钥只存 Keychain/Credential Manager。MVP 无本地向量库、Embedding、知识图谱和跨设备密钥同步。

上下文默认保留 90 天，Recording 原始素材 30 天，任务附件 7 天；轨迹与固定内容长期保留。删除同步清理索引、附件和未发送 Outbox。

## 非功能与发布

2026-09-14后续用户变更：当前研发阶段以功能闭环为通过依据；下列性能数值保留为优化目标，暂不阻断功能推进，发布前重新评审。具体阶段决定见AD-E0-01；安全、协议及数据一致性约束继续有效。

- 空闲 CPU 平均低于 1%，内存目标低于 150MB，托盘至可用低于 3 秒，窗口变化至状态更新低于 300ms。
- 重型 Worker 按需启动、空闲退出；解析、加密和索引不得阻塞 UI。
- 日志不得记录正文、截图、输入、完整命令输出或 Agent Payload。
- 一次发布包含 desktop、CLI、MCP、IPC 协议、迁移和 Driver manifest；版本固定，不用 latest。
- 数据库仅向前迁移且升级前备份；更新签名，macOS notarize，Windows code-sign；只设 dev/stable 通道。

## MVP 明确不做

云端服务、内置通用 Agent/首次计划或语义 replan 的慢脑规划器（AD-EX-01 有界 Jev 快脑除外）、完整 Event Sourcing、通用 HTTP Server、全盘采集、本地语义知识库、Office COM/AppleScript/WPS 插件和多个 CUA 同时控制桌面。

2026-09-14创建权限补充（Accepted AD-AG-01）：任务只由已连接且认证/握手的Agent经统一Gateway创建，不支持人工手动创建；用户仍可确认和操作已有任务。具体创建协议/幂等存储按AG-S2联审，未定稿不开放写入口。

2026-09-14人工接管补充（停止触发由2026-09-28 Accepted AD-CU-07修订）：显式人工接管已有任务时记录user来源行为；交回归属Agent前保存证据并新鲜Observe，Agent显式决策后重新准入，禁止自动恢复。普通输入不自动暂停也不自动开始Recording，隐私排除与单设备一Recording约束不变。

任务登记首批协议/幂等设计见Accepted AD-AG-02：Gateway 1.1的task.create仅登记created，schema2→3追加原子幂等表；本地联调用私有stdio测试夹具，生产连接认证/IPC仍独立门禁。

2026-09-17 Agent输入补充（Accepted AD-VI-02）：显式用户输入通过已绑定`AgentSession`的双工信道发送`agent.input`；本地UDS/Named Pipe与云端主动WSS复用同一协议及确认语义，不使用MCP反向注入，不把输入正文写入任务库、事件、Outbox或日志。

2026-11-17 会议伴听技术路线补充（[AD-VI-03](AD-VI-03-MEETING-AUDIO-ROUTE.md)，2026-11-26 到期复核为 Rejected）：本轮隔离 Spike 取得部分 Windows 机制证据，缺双平台与原生闭环；系统混音不得伪装成会议对方，不接产品协议、持久化或正式 UI。

2026-11-18 MeetMind 录音拆分路线（[AD-VI-04](AD-VI-04-CLOUD-MEETING-AUDIO-SPLIT.md)，2026-11-26 到期复核为 Rejected）：用户选定“Yonder 原生双路采集 + 独立云端流式 ASR”的目标方向仍保留；本轮公开样本没有关闭真实云端、双平台与隐私门禁。MeetMind 文件 Worker 仅作离线基线，Yonder 仍为云端客户端；不得因本条开启产品上传或引入端侧大模型包。

研发私有stdio正式宿主接入见[AD-AG-03](AD-AG-03-DESKTOP-STDIO-DEVELOPMENT.md)，不替代生产本地Socket认证。

未开始任务取消子范围按[AD-TM-04](AD-TM-04-PENDING-CANCELLATION.md)，执行中停止确认仍待TM-S3。

用户已结束任务删除按[AD-TM-05](AD-TM-05-TERMINAL-TASK-DELETION.md)，保留防重放及无正文删除Outbox事实。

2026-09-14用户澄清覆盖AD-TM-05：当前删除入口仅取消、数据保留，按[AD-TM-06](AD-TM-06-CANCEL-RETAIN-DATA.md)撤销清理并兼容未使用实验格式。

2026-09-14 接管工作定位：Accepted AD-CU-03确认macOS隔离基线使用CU内部原生AX/CoreGraphics前置/恢复目标；trycua SDK没有精确focus接口，不能用frame调整替代。生产WorkRef/控制事务/宿主权限和多Space/显示器仍未定稿/验证，不提前启用任务接管或Recording。
