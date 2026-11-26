# 任务

- [x] 复核CX-S2三份设计、Accepted AD-CX-01/02与Windows能力研究结论
- [x] 创建proposal/design/tasks/delta spec并关联Story
- [x] 在当前代码上建立Windows正式产品失败复现，定位失败阶段且不记录敏感内容
- [x] 增加受控Named Pipe Agent附件接收器，验证begin/chunk/finish/input与PNG解码
- [x] 提交最小根因修复；不得新增协议、持久化、连接或状态所有者
- [x] 添加协议/Application/Desktop合约测试及96/192 DPI产品回归
  - [x] 既有Desktop状态/generation、Windows捕获和前端降级合约回归通过
  - [x] 192 DPI正式产品accepted闭环通过
  - [x] 96 DPI正式产品accepted闭环通过
- [ ] 生成accepted、unsupported、rejected、unknown/断连和旧generation隔离的Windows原生结构化证据
  - [x] accepted结构化证据已生成且不含截图、正文、base64、哈希或本机路径
- [ ] 创建独立Verification Goal，由非实现者干净构建并复跑矩阵
- [ ] 独立验证PASS后Archive；失败返回实现阶段
