# VI-S2 Spike 独立 Verification Goal

状态：未通过（2026-11-26 到期复核）。关联 [Story VI-S2](../../../docs/specs/epic-VI/story-VI-S2/README.md)、[AD-VI-03](../../../_bmad-output/planning-artifacts/architecture/architecture-Yonder-2026-09-09/AD-VI-03-MEETING-AUDIO-ROUTE.md)、本 Change 与 [统一样本](sample-catalog.md)。

验证者独立核对未授权零采集、Windows/macOS 双路原生结果、ASR 中文部分/最终、停止释放、有界队列、失败/设备/权限矩阵、源码与制品哈希及 VI2-01～11 逐条映射。探针能枚举端点只算能力前置，不等于实际采集、ASR 或产品 ready。当前本机只做 Windows 测试、没有 Mac 环境，macOS 记 `environment_unavailable`。不改代码、不用模拟样本冒充原生证明；失败返回实施阶段，全部通过并修订 AD 后方可接受路线。

当前 [Windows 零采集预检](../../../docs/specs/epic-VI/story-VI-S2/evidence/windows-endpoint-preflight-2026-11-17.md)只覆盖端点/格式与默认拒绝；ML-02～10 和 Windows 双路/ASR 均未 PASS，独立 Goal 保持未通过。

用户显式授权后的 [Windows 5 秒双路原生样本](../../../docs/specs/epic-VI/story-VI-S2/evidence/windows-dual-capture-2026-11-17.md)显示当前默认输出 loopback 与麦克风流均打开、收到帧并停止成功；这只部分覆盖 ML-02 和 ML-09，不含来源隔离、异常释放或 ASR。完整 Goal 仍未通过。

[Windows 公开中文 ASR 文件对照](../../../docs/specs/epic-VI/story-VI-S2/evidence/windows-public-asr-smoke-2026-11-17.md)对两个模型包 WAV 解码非空，但 `is_final=false`，无双路实时流或本机音频接线；ML-07 尚未通过。

[Windows 公开 WAV 双流隔离对照](../../../docs/specs/epic-VI/story-VI-S2/evidence/windows-dual-public-asr-2026-11-17.md)证明同一 C API 识别器内两在线流交错输入的结果分别匹配等分块单路对照，且各有多次部分更新。它不含本机实时采集、最终片段语义或音频来源归属；ML-07 仍未完整通过。

仓库全局 `python3 scripts/check_architecture.py` 在当前干净基线的 `CU-S4/product-requirements.md` 已因缺少精确 `## 范围与非目标` 标题退出 1；该文件在此独立 worktree 未修改。VI-S2 新文档链接目标检查为 0 缺失，`git diff --check` 通过。全局门禁不得因既有失败而假报通过，也不在此 Spike 内改动无关 CU-S4。

2026-11-26 到期结论：缺 macOS 原生样本、真实会议应用、Windows 采集到双路 ASR 闭环与完整失败矩阵，独立 Goal 不通过。本轮 AD-VI-03 判为 Rejected；不得 Archive 为 Done 或开启 VI-S2 产品接线。
