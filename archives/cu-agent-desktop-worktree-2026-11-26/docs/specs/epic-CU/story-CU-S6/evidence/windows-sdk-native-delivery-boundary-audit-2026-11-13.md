# Windows trycua 原生交付边界审计（2026-11-13）

## 对象与方法

锁定包 `@trycua/cua-driver@0.25.0`；Windows DLL 为 `apps/desktop/cua/node_modules/@trycua/cua-driver-win32-x64-msvc/cua_driver_sdk.dll`，SHA-256 `f87081b677968bec360206e3c90774df010eec0385f3e87d8b3574f78150f82f`。只读取本机安装包的 JS/FFI 绑定和 PE 导出表；没有执行真实 CUA 动作。REA 对 `dist` 目录中五个选定 JS 文件完成静态解析，证据 ID `ev_8fa1beea44369ec7431f1704aeb38f7ede12478dd7d0a2942ec245f3990b508e`；另 13 个清单文件未作语义解析，分析结果不代表运行时调用证明。

## 已观察

1. `crates/adapters/src/cua_worker.mjs` 先调用 `get_window_state`，再调用 `driver.callTool(request.tool_name, JSON.stringify(actionArgs))`。窗口目标 PID/ID 只在非 `scope=desktop` 且 SDK schema 含对应字段时注入。
2. 安装包 `dist/native/cua_driver_sdk.js` 第 2895–2901 行的 `CuaDriver.callTool(name, argumentsJson)` 将两个字符串通过 `FfiConverterString.lower` 交给 `uniffi_cua_driver_sdk_fn_method_cuadriver_call_tool`。`dist/native/cua_driver_sdk-ffi.js` 第 430 行把该函数声明为接收对象句柄和两个 RustBuffer。`dist/native/node-runtime.js` 第 26–35 行解析平台 DLL 并加载相邻 Node 原生模块。
3. 对上述 DLL 的 PE 导出表只读检查确有 `uniffi_cua_driver_sdk_fn_method_cuadriver_call_tool` 导出。JS 包装层没有在此调用点持有冻结的 Windows 窗口对象；其参数仍是动作名和 JSON 字符串。

## 未证明

DLL 内部如何解析 JSON、如何选择 UIA/Win32 输入路径，以及在最终副作用交付点是否复查并绑定同一窗口对象，均未取得可复核结论。REA/Ghidra 对 23,972,688 字节 DLL 的首次完整自动分析在配置的 330,000 毫秒启动期限内返回 `provider_timeout`，没有产出完整原生调用图；会话已关闭，未把不完整输出当作负向证据。没有重跑同一超时调用。

因此，此审计只把身份约束缺口从 JS 边界精确定位到原生 `call_tool` 及其下游；**不能据此判定 SDK 必然误投递，也不能把 WIN-CUA-01 判通过**。Windows 产品 `ComputerUsePort` 继续关闭。后续若重试原生分析，须按 REA 的大文件超时恢复步骤调整分析期限或明确减少分析覆盖，并把缩减造成的未知范围写入证据；任何动作验证仍受 AD-CU-09 Spike 门禁约束。
