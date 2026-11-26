# 会议双路音频技术路线增量规格

## Requirements

### Requirement: 显式授权的双路音频

候选只有在用户本轮明确开始后才能启动麦克风和系统声音；未授权与停止后，两路均不得继续采集。

#### Scenario: 未授权探针

Given 没有 `--authorized-start`，When 探针运行，Then 不调用采集 Start，输出 `capture_started=false`。

#### Scenario: 某一路不可用

Given 麦克风或系统声音端点不可用，When 用户尝试双路启动，Then 错误标明来源，另一条不被伪装成双路成功，允许用户明确选择仅麦克风。

### Requirement: 有界来源与转写

两路 PCM 只在有界内存中处理，事件必须分别标明“我的麦克风”和“系统声音”、单调时间及缺口；不能将系统混音自动称为会议对方。中文部分/最终转写须经原生样本证明。

#### Scenario: 系统声音含其他应用

Given 输出端点混有其他应用声音，When 产生系统声音事件，Then 来源保持“系统声音”，不生成对方身份。

### Requirement: 双平台门禁

Windows 和 macOS 使用统一样本。任一平台缺原生结果或 ASR 不可用时，VI-S2 产品实施不准入。

#### Scenario: 本机无 Mac

Given 只有 Windows 环境，When 完成 Windows 子范围，Then macOS 为 `environment_unavailable`，整体不标 PASS。
