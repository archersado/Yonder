# CU-S5 任务

- [x] AD-CU-08 先行记录 v2 边界、硬门槛与原期限
- [x] CU-S5 产品需求、架构设计、视觉交互设计及来源映射
- [x] OpenSpec Proposal、Design、Tasks、Delta Spec
- [x] 冻结 v2 样本目录与机器定义，继承并绑定 v1 全部 15 个必做样本
- [x] 建立只读来源门禁探针，核对 v1 revision、补丁和源码树哈希，并报告已知缺口
- [x] 建立 v2 独立源码准备和基线补丁集来源清单；明确尚无 v2 补丁、制品或动作授权
- [ ] 实施 v2 候选补丁、重算 patch/source/lock/制品 manifest，并双平台构建
- [ ] 完整固定 ref 到最终交付、物理注入和语义动作调用链及所有动作终端
- [ ] Windows 保留原生对象、同窗替换、整窗重建及完整 HWND 复用机制证据
- [ ] macOS AX 对象替换与窗口重建机制证据
- [ ] 双平台真实用户/其他注入/当前 Worker 合成输入归属及 observer 失效证据
- [x] Windows 自建窗口完成 10+10 次本进程/独立子进程同标记注入诊断；证实 Raw Input 可见且标记不能证明 Worker 归属，完整 INPUT-02 仍未通过
- [x] 建立独立 Verification Goal 的 V2-01～05 证据映射（待非实施者签署 FAIL/PASS 结果）
- [ ] 门禁通过后修订 ADR，再执行隔离 fixture 原生动作与 CU-S4 完整样本
- [ ] 独立 Verification Goal 复核 V2-01～05，更新 Accepted/Rejected ADR 结论并 Archive
