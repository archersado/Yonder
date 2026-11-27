// CU-S6 临时 Windows 运行时只读加载检查；不请求目标或调用动作工具。
import { pathToFileURL } from 'node:url';

const result = {
  schema_version: 'yonder-windows-cua-portable-runtime-read/v1',
  sdk_module_loaded: false,
  metadata_ok: false,
  admission_ready: false,
};
let driver;
try {
  const sdkPath = process.argv[2];
  if (!sdkPath) throw new Error('missing_sdk');
  const { CuaDriver } = await import(pathToFileURL(sdkPath).href);
  result.sdk_module_loaded = true;
  driver = CuaDriver.create(undefined);
  const metadata = await driver.metadata();
  result.metadata_ok = metadata !== null && metadata !== undefined;
} catch {
  // 只输出封闭状态，不输出运行时路径或 SDK 异常正文。
} finally {
  if (driver) {
    try { await driver.shutdown(); } catch {}
    try { driver.uniffiDestroy(); } catch {}
  }
  process.stdout.write(JSON.stringify(result) + '\n');
}
