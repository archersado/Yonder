// CU-S6 只读对照：不输出窗口内容，不调用任何动作工具。
import { readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

const result = {
  schema_version: 'yonder-windows-cua-sdk-target-read/v1',
  sdk_read_status: 'unavailable',
  metadata_ok: false,
  list_payload_keys: [],
  first_window_keys: [],
  listed_count: 0,
  pid_match_count: 0,
  id_match_count: 0,
  listed_matching_window: false,
  observe_ok: false,
  missing_observe_status: 'not_requested',
  admission_ready: false,
};

let driver;
try {
  const target = JSON.parse(readFileSync(0, 'utf8'));
  if (!Number.isSafeInteger(target.pid) || target.pid <= 0 ||
      !Number.isSafeInteger(target.window_id) || target.window_id <= 0) {
    throw new Error('invalid target');
  }
  const sdkPath = process.argv[2];
  if (!sdkPath) throw new Error('missing sdk');
  const { CuaDriver } = await import(pathToFileURL(sdkPath).href);
  driver = CuaDriver.create(undefined);
  await driver.metadata();
  result.metadata_ok = true;
  const listed = await driver.callTool('list_windows', JSON.stringify({ pid: target.pid }));
  if (listed.isError) throw new Error('list failed');
  const structured = value => value.structuredJson
    ? JSON.parse(value.structuredJson)
    : JSON.parse(value.rawJson ?? '{}').structuredContent ?? {};
  const payload = structured(listed);
  result.list_payload_keys = Object.keys(payload);
  const windows = payload.windows ?? [];
  result.listed_count = windows.length;
  result.first_window_keys = Object.keys(windows[0] ?? {});
  result.pid_match_count = windows.filter(window => Number(window.pid) === target.pid).length;
  result.id_match_count = windows.filter(window => Number(window.window_id) === target.window_id).length;
  const matching = windows.filter(window =>
    Number(window.pid) === target.pid && Number(window.window_id) === target.window_id);
  result.listed_matching_window = matching.length === 1;
  if (!result.listed_matching_window) {
    result.sdk_read_status = matching.length > 1 ? 'ambiguous' : 'not_found';
    if (target.observe_missing === true) {
      try {
        const stale = await driver.callTool('get_window_state', JSON.stringify({
          pid: target.pid,
          window_id: target.window_id,
          include_screenshot: false,
          max_elements: 100,
        }));
        result.missing_observe_status = stale.isError ? 'rejected' : 'accepted';
      } catch {
        result.missing_observe_status = 'threw';
      }
    }
  } else {
    const observed = await driver.callTool('get_window_state', JSON.stringify({
      pid: target.pid,
      window_id: target.window_id,
      include_screenshot: false,
      max_elements: 100,
    }));
    result.observe_ok = !observed.isError;
    result.sdk_read_status = result.observe_ok ? 'matched' : 'observe_failed';
  }
} catch {
  result.sdk_read_status = 'unavailable';
} finally {
  if (driver) {
    try { await driver.shutdown(); } catch {}
    try { driver.uniffiDestroy(); } catch {}
  }
  process.stdout.write(JSON.stringify(result) + '\n');
}
