# Q3 独立验证摘要

- `ref=7` — `verified`
  - 引用：`apps/desktop/src/main.rs:504-583 (region_preview_capture, region_preview_submit) @ 3643a0e`；`apps/desktop/src/main.rs:1230-1271 (main) @ 3643a0e`；`crates/application/src/agent_input.rs:67-98 (submit_selection) @ 3643a0e`
  - Windows 分支调用原生区域捕获并编码 PNG，相关命令及 `AgentInputHub` 已在组合根注册，提交时形成 `ImagePng` Agent attachment。
- `ref=8` — `verified`
  - 引用：`apps/desktop/ui/pet.html:11 (voice-trigger) @ 3643a0e`；`apps/desktop/ui/pet.js:524-530 (voiceTrigger click listener) @ 3643a0e`；`apps/desktop/src/main.rs:879-899 (voice_input_open, voice_input_start) @ 3643a0e`；`apps/desktop/src/voice_input.rs:129-149 (start) @ 3643a0e`；`apps/desktop/src/voice_input.rs:248-257 (start_native) @ 3643a0e`
  - 桌宠有语音入口和已注册命令；Windows 启动明确返回原生 Adapter 尚在 Spike 验证中。
- `ref=9` — `verified`
  - 引用：`spikes/windows-context-native-messaging/RESULTS.md:5-22 (已通过) @ 3643a0e`；`apps/desktop/src/main.rs:1230-1271 (main) @ 3643a0e`
  - Spike 有前台窗口、Native Messaging 和显式 Recording 结果；产品组合根未注册或管理相应 Windows 实现。
