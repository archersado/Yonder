---
type: codebase
subject: windows capability verification
repository: /mnt/d/workspace/yonder
commit: 3643a0e5f77c584c81eb4849aaf622b7fdd94cce
short_commit: 3643a0e5f77c
branch: story/cu-s2-windows-skydriver-validation
validation: normal
codebase_file_budget: 15
codebase_history_budget: 10
created: 2026-11-04
---

# Questions

1. **how does X work** — Windows 桌面启动时，本地 Agent 接入、Gateway、任务控制和能力发现实际上如何装配？
2. **how does X work** — CUA、BUA、Command、File、Document 各执行链在 Windows 上分别接到了哪一层，在哪里返回 unavailable 或尚未装配？
3. **where does X live** — 圈选截图、原生上下文、Recording、语音/附件输入在 Windows 上有哪些真实产品入口与原生实现？
4. **how does X work** — SQLite/Outbox、Credential、Jev/快脑和恢复语义有哪些 Windows 集成测试，哪些只有库级或其他平台证据？
5. **what touches X** — Windows 原生/E2E 探针实际证明了哪些链路；哪些仅证明隔离组件，没有证明正式 Yonder 产品链？
6. **why is X this way** — “Windows 暂缓”和“Spike 通过但产品未接线”这两种模式是何时进入历史的？

# Search boundaries

- Read the repository only at commit `3643a0e5f77c584c81eb4849aaf622b7fdd94cce`.
- Exclude `_bmad-output/`, `_bmad/`, `docs/specs/`, and `openspec/` from every search because they state intent rather than implementation fact.
- Product source, tests, scripts, `spikes/`, and native evidence outside the excluded paths are admissible.
- Each analyzer may cite at most 15 files. History work may inspect at most 10 commits.
- Every claim must cite `path:line (symbol) @ 3643a0e5f77c584c81eb4849aaf622b7fdd94cce` or a git commit.
