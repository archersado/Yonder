# VI-S2 Spike 任务

- [x] 先行 Proposed AD-VI-03，固定状态所有者、期限、范围与淘汰门槛
- [x] 审阅 VI-S2 三份设计并映射产品简报、后续用户变更和验收
- [x] 建立 Spike proposal/design/tasks/delta spec、统一样本和独立 Verification Goal
- [x] Windows 零采集端点探针与本机结构化证据；默认双路探针零采集、无效时限拒绝
- [x] Windows 当前默认设备显式 5 秒双路启动、帧计数和停止成功；见 Story 原生证据
- [ ] Windows 单路暂停/恢复、设备/权限故障与进程退出释放证据
- [x] Windows 固定离线 ASR 候选：两个公开中文 WAV 均解码非空；记录运行库、模型、脚本哈希及 `is_final=false`
- [x] Windows 同一 C API 双在线流公开 WAV 交错输入与单路等分块对照；两路哈希各自一致、部分结果多次更新
- [ ] Windows 双路在线 ASR、部分/最终语义、延迟/内存和失败路线淘汰
- [ ] macOS 对应原生样本；当前环境 `environment_unavailable`
- [ ] 同一候选两平台通过后修订 AD-VI-03，再生成 VI-S2 产品实施 Change
- [ ] 非实施者独立复核；通过后才可 Archive
