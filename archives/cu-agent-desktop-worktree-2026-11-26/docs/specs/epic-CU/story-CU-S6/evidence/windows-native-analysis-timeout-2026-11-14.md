# Windows trycua DLL 原生分析重试（2026-11-14）

对象仍为 `cua_driver_sdk.dll`，SHA-256 `f87081b677968bec360206e3c90774df010eec0385f3e87d8b3574f78150f82f`。第一次 REA/Ghidra 自动分析在 330 秒服务端期限内返回 `provider_timeout`。按其大文件恢复指引把 `ghidra.startup_timeout_ms` 临时设为 600000 后重开同一对象，仅重试目标导出名的 `search_procedures`。

第二次调用在 REA 客户端 450 秒 `tools/call` 期限到达时结束，未返回函数结果。客户端超时不能证明服务端分析已经完成、失败或目标代码缺失；没有重复该调用。会话状态检查显示目标仍打开、`cleanup_pending=false`，随后主动关闭会话。当前只有 JS→UniFFI→DLL 导出边界的可复核证据；DLL 内部窗口身份校验及最终副作用投递路径仍未知。此项不能使 WIN-CUA-01 或 AD-CU-09 条件 1 通过。

如需再做深度分析，须先把 REA 客户端 `mcp_servers.<server>.tool_timeout_sec` 设到高于服务端分析期限并留出查询/清理余量，或使用不受 MCP 客户端期限限制的 CLI；不能仅继续调大服务端 `ghidra.startup_timeout_ms` 后重复相同调用。
