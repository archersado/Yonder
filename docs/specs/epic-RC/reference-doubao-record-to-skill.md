# 豆包“录制并创建技能”参考调查（2026-11-04）

## 调查边界与证据

用户提供的 `C:\Users\jian.gong\Desktop\豆包.lnk` 指向 `D:\softwares\Doubao\Doubao.exe`。本次只对本机已安装包做静态分析，并只读查看已运行窗口；未启动录制、创建技能或执行回放。REA CLI 分析了两个明确选定的 JavaScript 目录：

| 目标 | REA Evidence | 静态结论范围 |
|---|---|---|
| `app/local_webcontents/apps/entry-main` | `ev_fa16314f3e8df4775a6b159647165a0f9cbd330de2bddd2aa16e34cdb0bd914c`；目录 SHA-256 `6aa0340175ee4cd1939f83c637280a3611f32a829bf9771a60dcf75df92c67ff` | 启动入口与接口桥接；不能证明录制流程 |
| `app/local_webcontents/extensions/rpa-component-extension` | `ev_01cd9e810c10c9d77c6a0c7d001e68b36b66172b1bc4614050ce699652211098`；目录 SHA-256 `d05721daeea7f31a2a77d73c9e5ee08107c36a5f18437e75a9e039d45813cf86` | 内置浏览器自动化扩展；代码经混淆，REA 语义图为部分覆盖 |

两个完整 Evidence bundle 仅保存在调查机的 `/tmp/doubao-entry-main-rea.json` 和 `/tmp/doubao-rpa-extension-rea.json`，不进入仓库。Windows 运行窗口的只读截图显示“豆包工作”中的一段既有对话，不能当作产品功能的运行验证。当前 REA 的 `observe-native-ui` 只支持 macOS，未取得豆包 Windows UI 的 REA 运行态 Evidence。

## 已观察到的实现事实

1. 浏览器扩展声明 `debugger`、`tabs`、`storage`、`nativeMessaging` 等权限，名称为“豆包浏览器自动化助手”，版本 `0.21.30`；这是浏览器作用域，不能外推为全桌面采集。
2. 扩展脚本持有 `recording` 状态，包括 `active`、`id`、标签页、标题、起止时间和事件；事件有 `event_id`、`seq`、`logical_tab_id`。停止路径构造版本为 `3` 的记录元数据，包含 `event_count`、`redaction_count`、`gaps`、`evidence_gaps`、`recoveries` 和 `final_checkpoint`，并生成带哈希与大小等字段的产物清单。依据为上述扩展 Evidence 及安装包中的 `background.js` 静态字段；混淆后的动态调用关系仍未知。
3. 对已安装 `local_webcontents` 中的 JS/HTML/JSON 做定界文本检索，只有该扩展的弹窗 HTML 命中“录制”；未找到“录制并创建技能”或“创建技能”的前端文案。这个阴性结果只覆盖所选本地资源，不覆盖远程页面、原生代码或运行时下发资源。
4. `task-mode-resource/runtime-bundle/manifest.json` 含独立的预置 `skill_meta_list` 和技能包 ZIP；这证明安装包带有预置技能资源，不证明录制结果会自动转换为这些包。

## 对 Yonder 的还原边界

用户这次提出的“录制并创建技能”应定义为**用户示教产生的可复用流程**。它与 AG-S4 的**可安装 Agent 使用说明 Skill**是两种不同产物；不能把录制时间线直接写成 `SKILL.md`，也不能让生成物绕过 Yonder Gateway、任务授权、前台租约和逐步 Observe。

现有 RC-S1 负责手动采集、来源分类、隐私排除和不可变时间线；RC-S2 负责派生可审阅的版本化 Trajectory、确认回放与流程库。若要对用户呈现“创建技能”，建议在 RC-S2 的审阅和保存之后增加一个明确的用户流程：命名和说明用途、标出可编辑参数、校验目标和证据缺口、试运行、保存版本、通过既有 Agent Gateway 调用。这里是待审设计建议，不是已观察到的豆包行为。

## 仍需验证的关键问题

- 豆包 Windows 客户端当前账号是否真的开放**桌面**“录制并创建技能”，以及入口、开始/暂停/停止、审阅、保存和再次调用的实际界面与结果。现有静态证据仅能确认浏览器扩展的录制结构。
- 录制是否跨原生应用，如何排除密码框、系统安全界面及用户排除应用；是否保存截图、输入正文，数据保留和上传边界是什么。
- 生成物的真实格式、参数化能力、失败修订与版本语义。预置技能 ZIP 与用户生成技能之间的关系未知。
- Yonder 的 AD-RC-01 仍为 Proposed，Windows 采集、产品持久化与回放尚未定案；RC-S1 的 Windows 样本及 RC-S2 的双平台原生验证是产品接线前置条件。

## 建议的下一段工作

先取得豆包该入口的一次有界真实演示或可复核的录屏/界面证据，记录“开始→停止→审阅→保存→再次调用”的可见状态及失败分支。并行完成 Yonder Windows 无正文采集 Spike，更新 AD-RC-01 与 RC-S1/RC-S2 三份设计；明确用户生成流程与 AG-S4 的边界后，按 Story→OpenSpec→实现→独立 Verification Goal 接线。未通过这些门禁前，本文只作为参考调查，不宣称 Yonder 已具备该功能。
