# Q4 独立验证摘要

- `ref=10` — `verified`
  - 引用：`.github/workflows/architecture.yml:13-19,44-47 (workspace) @ 3643a0e`；`crates/adapters/src/task_store.rs:3231-3315 (unencrypted_storage_persists_recovers_rolls_back_and_preserves_rejected_files) @ 3643a0e`；`apps/desktop/src/lib.rs:764-810 (host_locks_recovers_and_queries_real_tasks_without_trusting_request_identity) @ 3643a0e`
  - Windows CI 执行 Adapter 库级 SQLite/Outbox/recovery 测试与 `TaskHost` 宿主恢复测试；未发现打包产品重启后的 `running→interrupted` E2E。
- `ref=11` — `verified`
  - 引用：`spikes/encrypted-context-storage/credential-manager.ps1:7-62 (CredentialProbe) @ 3643a0e`；`apps/desktop/src/lib.rs:177-206 (TaskHost::open) @ 3643a0e`
  - Credential Manager 接线仅在隔离 Spike；产品 `TaskHost::open` 使用 `SqliteTaskStore::open_unencrypted`。
- `ref=12` — `verified`
  - 引用：`crates/application/src/jev_config.rs:58-115 (JevConfig::validate) @ 3643a0e`；`crates/adapters/src/task_store.rs:2705-2728 (jev_config_roundtrips_and_uses_one_row) @ 3643a0e`；`spikes/jev-ultrafast/README.md:1-34 (EX-S1 Jev Ultrafast 隔离探针) @ 3643a0e`
  - Windows CI 覆盖配置校验与 SQLite 单行持久化；隔离探针不接 Gateway、SQLite、任务状态或真实任务，且 Windows 执行暂缓。
