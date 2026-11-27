// CU-S6 只读枚举锁定 SDK 的工具输入字段；不调用任何桌面工具。
import { pathToFileURL } from 'node:url';

const result = {
  schema_version: 'yonder-windows-cua-sdk-target-binding-inventory/v1',
  inventory_ok: false,
  actions: [],
  admission_ready: false,
};
let driver;
try {
  const sdkPath = process.argv[2];
  if (!sdkPath) throw new Error('missing_sdk');
  const { CuaDriver } = await import(pathToFileURL(sdkPath).href);
  driver = CuaDriver.create(undefined);
  await driver.metadata();
  const inventory = JSON.parse(await driver.listToolsJson());
  const tools = Array.isArray(inventory) ? inventory : inventory.tools ?? [];
  const names = ['click', 'double_click', 'press_key', 'type_text', 'bring_to_front', 'launch_app', 'get_window_state'];
  result.actions = names.map(name => {
    const descriptor = tools.find(tool => tool.name === name);
    const properties = (descriptor?.inputSchema ?? descriptor?.input_schema ?? {}).properties ?? {};
    return {
      name,
      present: Boolean(descriptor),
      accepts_pid: Object.hasOwn(properties, 'pid'),
      accepts_window_id: Object.hasOwn(properties, 'window_id') || Object.hasOwn(properties, 'windowId'),
      accepts_element_token: Object.hasOwn(properties, 'element_token'),
      accepts_scope: Object.hasOwn(properties, 'scope'),
    };
  });
  result.inventory_ok = true;
} catch {
  // 不输出异常、路径或 SDK Payload。
} finally {
  if (driver) {
    try { await driver.shutdown(); } catch {}
    try { driver.uniffiDestroy(); } catch {}
  }
  process.stdout.write(JSON.stringify(result) + '\n');
}
