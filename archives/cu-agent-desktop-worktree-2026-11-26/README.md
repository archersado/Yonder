# CUA Windows 与 agent-desktop 工作树历史归档

本目录保存 `story/cu-s5-agent-desktop-v2-spike` 工作树截至提交 `9ec905e68d034df75cf97cee8e9dcfed9ec18c78` 的 CUA 研究、Story、OpenSpec、结构化证据与隔离探针源码。归档范围为从 `3643a0e5f77c584c81eb4849aaf622b7fdd94cce` 到该提交之间变更的 221 个 CUA 相关文件；目录下保留原相对路径。工作树中的 CX-S2 截图修复、Windows 能力调研与 RC 参考资料已分别进入 `dev` 的正常目录，不在此重复。

## 合并决定

本目录是历史快照，不是当前规划入口、产品实现或 Accepted 架构决策。当前规划仍以仓库根目录的 `docs/specs/README.md` 和架构目录为准。归档中的 `CU-S4/S5/S6` 与当前 `dev` 上不同的 Story 重名；归档中的 `AD-CU-07/08/09/10` 文件名也与当前架构决策编号冲突。直接将它们写入现行目录会改变既有决策的含义，因此保留在独立命名空间。归档内的链接和命令须按历史工作树语境理解。

原工作树的 AD-CU-07、AD-CU-08 已标记 Rejected；AD-CU-09、AD-CU-10 仍是 Proposed，且各自验证期限已经过去。Windows 探针和证据不构成双平台验收，也不授权产品 CUA 派发或替换当前 Driver。若后续重新启用某条路线，应先按现行架构流程建立不冲突的 Story、限期 Spike 和 ADR，重新验证 Windows/macOS，再实施产品接线。

## 查阅入口

- [agent-desktop Driver Spike](spikes/agent-desktop-driver/README.md)
- [agent-desktop v2 输入可见性 Spike](spikes/agent-desktop-driver-v2/README.md)
- [Windows CUA 准入探针](spikes/cua-windows-admission/README.md)
- [可信交付 Spike](spikes/agent-desktop-trusted-delivery/README.md)
- [CU-S4 历史 Story](docs/specs/epic-CU/story-CU-S4/README.md)
- [CU-S5 历史 Story](docs/specs/epic-CU/story-CU-S5/README.md)
- [CU-S6 历史 Story](docs/specs/epic-CU/story-CU-S6/README.md)
- [CU-S7 历史 Story](docs/specs/epic-CU/story-CU-S7/README.md)

归档只保存文本和源码，没有构建产物。可在相应子目录独立运行探针；探针结果仍须遵守现行安全围栏。
