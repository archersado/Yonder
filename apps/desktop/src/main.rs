use serde::{Deserialize, Serialize};
use std::{
    collections::BTreeMap,
    ffi::{CStr, c_char},
    path::PathBuf,
    sync::{Arc, Mutex, OnceLock},
    time::{SystemTime, UNIX_EPOCH},
};
#[cfg(target_os = "windows")]
use std::sync::atomic::{AtomicU64, Ordering};
#[cfg(target_os = "windows")]
use base64::Engine as _;
use tauri::{
    Manager, State, WebviewWindow,
    menu::{Menu, MenuItem},
    tray::TrayIconBuilder,
};
use yonder_adapters::pet_pack;
use yonder_desktop::TaskHost;
mod pet_window;
mod release_contract;
mod voice_input;
#[cfg(target_os = "windows")]
mod region_capture_windows;

struct TaskState(Arc<Mutex<Option<TaskHost>>>);
struct PreviewState(Mutex<yonder_application::region_preview::Session>);
const REGION_PREVIEW_TITLE: &str = "Yonda · 圈选提问";

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct FileGrantView {
    grant_id: String,
    purpose: &'static str,
    expires_at_ms: u64,
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct CommandApprovalSummaryView {
    command_id: String,
    state: &'static str,
    expires_at_ms: u64,
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct CommandApprovalPreviewView {
    command_id: String,
    program: String,
    args: Vec<String>,
    cwd: String,
    env: BTreeMap<String, String>,
    timeout_ms: u64,
    expires_at_ms: u64,
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct CuaIntentPreviewView {
    intent_ref: String,
    confirmation_ref: String,
    target: String,
    message: String,
    expires_at_ms: u64,
}

fn cua_intent_preview_view(
    value: yonder_application::cua_intent::CuaIntentPreview,
) -> CuaIntentPreviewView {
    CuaIntentPreviewView {
        intent_ref: value.intent_ref,
        confirmation_ref: value.confirmation_ref,
        target: value.target,
        message: value.message,
        expires_at_ms: value.expires_at_ms,
    }
}

fn command_approval_summary_view(
    value: yonder_application::command_approval::CommandApprovalSummary,
) -> CommandApprovalSummaryView {
    use yonder_application::command_approval::CommandApprovalState;
    CommandApprovalSummaryView {
        command_id: value.command_id,
        state: match value.state {
            CommandApprovalState::AwaitingUser => "awaiting-user",
            CommandApprovalState::Approved => "approved",
        },
        expires_at_ms: value.expires_at_ms,
    }
}

fn command_approval_preview_view(
    value: yonder_application::command_approval::CommandApprovalPreview,
) -> CommandApprovalPreviewView {
    CommandApprovalPreviewView {
        command_id: value.command_id,
        program: value.request.program,
        args: value.request.args,
        cwd: value.request.cwd,
        env: value.request.env,
        timeout_ms: value.request.timeout_ms,
        expires_at_ms: value.expires_at_ms,
    }
}

fn is_command_approval_window(label: &str) -> bool {
    matches!(label, "task-space" | "command-approval")
}

fn file_grant_purpose(
    value: &str,
) -> Result<yonder_application::file_authorization::FileGrantPurpose, String> {
    use yonder_application::file_authorization::FileGrantPurpose;
    match value {
        "read" => Ok(FileGrantPurpose::Read),
        "create-new" => Ok(FileGrantPurpose::CreateNew),
        "replace" => Ok(FileGrantPurpose::Replace),
        "trash" => Ok(FileGrantPurpose::Trash),
        _ => Err("文件授权用途无效".into()),
    }
}

fn file_grant_view(
    value: yonder_application::file_authorization::FileGrantSummary,
) -> FileGrantView {
    use yonder_application::file_authorization::FileGrantPurpose;
    FileGrantView {
        grant_id: value.grant_id,
        purpose: match value.purpose {
            FileGrantPurpose::Read => "read",
            FileGrantPurpose::CreateNew => "create-new",
            FileGrantPurpose::Replace => "replace",
            FileGrantPurpose::Trash => "trash",
        },
        expires_at_ms: value.expires_at_ms,
    }
}

fn choose_file_for_grant(
    purpose: yonder_application::file_authorization::FileGrantPurpose,
) -> Result<Option<PathBuf>, String> {
    #[cfg(target_os = "macos")]
    {
        use yonder_application::file_authorization::FileGrantPurpose;
        let selected = match purpose {
            FileGrantPurpose::CreateNew => rfd::FileDialog::new()
                .set_title("选择新建文件的位置")
                .save_file(),
            FileGrantPurpose::Read => rfd::FileDialog::new()
                .set_title("选择要授权读取的文件")
                .pick_file(),
            FileGrantPurpose::Replace => rfd::FileDialog::new()
                .set_title("选择要授权替换的文件")
                .pick_file(),
            FileGrantPurpose::Trash => rfd::FileDialog::new()
                .set_title("选择要移入回收站的文件")
                .pick_file(),
        };
        let Some(selected) = selected else {
            return Ok(None);
        };
        if matches!(purpose, FileGrantPurpose::Replace | FileGrantPurpose::Trash) {
            let description = if purpose == FileGrantPurpose::Replace {
                "允许 Agent 后续替换该文件吗？"
            } else {
                "允许 Agent 后续将该文件移入回收站吗？"
            };
            let confirmed = matches!(
                rfd::MessageDialog::new()
                    .set_title("确认文件授权")
                    .set_description(description)
                    .set_level(rfd::MessageLevel::Warning)
                    .set_buttons(rfd::MessageButtons::OkCancel)
                    .show(),
                rfd::MessageDialogResult::Ok | rfd::MessageDialogResult::Yes
            );
            if !confirmed {
                return Ok(None);
            }
        }
        Ok(Some(selected))
    }
    #[cfg(not(target_os = "macos"))]
    {
        let _ = purpose;
        Err("Windows 文件授权入口仍在验证中".into())
    }
}

fn region_preview_clean_title(reason: Option<&str>, event_at_ms: Option<u64>) -> String {
    let reason = match reason {
        Some("escape") => "escape",
        Some("toolbar-cancel") => "toolbar-cancel",
        Some("review-cancel") => "review-cancel",
        Some("timeout") => "timeout",
        Some("close-button") => "close-button",
        Some("app-switch") => "app-switch",
        Some("display-change") => "display-change",
        Some("reselect-error") => "reselect-error",
        Some("review-error") => "review-error",
        Some("submitted") => "submitted",
        _ => "close",
    };
    let now = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_or(0, |value| value.as_millis() as u64);
    format!(
        "Yonda · 圈选提问 [idle image=0 selection=0 stroke=0 reason={reason} latency_ms={}]",
        event_at_ms.map_or(0, |at| now.saturating_sub(at))
    )
}

fn should_clear_region_after_application_switch(
    phase: yonder_application::region_preview::Phase,
) -> bool {
    phase != yonder_application::region_preview::Phase::Capturing
}

#[cfg(test)]
mod preview_title_tests {
    use super::*;
    #[test]
    fn cleanup_reason_is_bounded() {
        assert!(region_preview_clean_title(Some("escape"), None).contains("reason=escape"));
        assert!(region_preview_clean_title(Some("app-switch"), None).contains("reason=app-switch"));
        assert!(region_preview_clean_title(Some("untrusted"), None).contains("reason=close"));
    }

    #[test]
    fn expected_activation_switch_during_capture_does_not_clear_preview() {
        assert!(!should_clear_region_after_application_switch(
            yonder_application::region_preview::Phase::Capturing
        ));
        assert!(should_clear_region_after_application_switch(
            yonder_application::region_preview::Phase::Selecting
        ));
        assert!(should_clear_region_after_application_switch(
            yonder_application::region_preview::Phase::Reviewing
        ));
    }

    #[test]
    fn capture_failure_enters_text_only_review() {
        let state = PreviewState(Mutex::new(yonder_application::region_preview::Session::default()));
        {
            let mut session = state.0.lock().unwrap();
            session.begin(None).unwrap();
            session.capture().unwrap();
        }
        let generation = state.0.lock().unwrap().generation();
        assert_eq!(capture_failure(&state, generation, "capture-failed"), Err("capture-failed".into()));
        let mut session = state.0.lock().unwrap();
        assert_eq!(session.snapshot(), (yonder_application::region_preview::Phase::Reviewing, 0));
        assert_eq!(session.begin_submission(), Ok(None));
    }

    #[test]
    fn stale_capture_failure_does_not_change_the_new_generation() {
        let state = PreviewState(Mutex::new(yonder_application::region_preview::Session::default()));
        let old_generation = {
            let mut session = state.0.lock().unwrap();
            session.begin(None).unwrap();
            session.capture().unwrap();
            let generation = session.generation();
            session.clear();
            session.begin(None).unwrap();
            session.capture().unwrap();
            generation
        };
        assert_eq!(capture_failure(&state, old_generation, "capture-failed"), Err("capture-stale".into()));
        assert_eq!(state.0.lock().unwrap().snapshot().0, yonder_application::region_preview::Phase::Capturing);
    }

    #[test]
    fn late_capture_success_does_not_populate_cancelled_or_new_session() {
        let state = PreviewState(Mutex::new(yonder_application::region_preview::Session::default()));
        let cancelled_generation = {
            let mut session = state.0.lock().unwrap();
            session.begin(None).unwrap();
            session.capture().unwrap();
            let generation = session.generation();
            session.clear();
            generation
        };
        assert_eq!(capture_success(&state, cancelled_generation, "iVBORw0KGgo=".into()), Err("capture-stale".into()));
        assert_eq!(state.0.lock().unwrap().snapshot(), (yonder_application::region_preview::Phase::Idle, 0));

        let new_generation = {
            let mut session = state.0.lock().unwrap();
            session.begin(None).unwrap();
            session.capture().unwrap();
            session.generation()
        };
        assert_ne!(new_generation, cancelled_generation);
        assert_eq!(capture_success(&state, cancelled_generation, "iVBORw0KGgo=".into()), Err("capture-stale".into()));
        assert_eq!(state.0.lock().unwrap().snapshot(), (yonder_application::region_preview::Phase::Capturing, 0));
    }

    #[test]
    fn frontend_capture_errors_use_existing_text_only_transition() {
        let script = include_str!("../ui/region-preview.js");
        assert!(script.contains("await showTextOnly(rect,captureFeedback(message),true)"));
    }

    #[test]
    fn viewport_rect_maps_to_negative_monitor_coordinates_without_clamping() {
        let rect = RegionRect { x: 100.0, y: 50.0, width: 240.0, height: 160.0, viewport_width: 1920.0, viewport_height: 1040.0 };
        assert_eq!(physical_region(&rect, tauri::PhysicalPosition::new(487, -1040), tauri::PhysicalSize::new(1920, 1040)), Some((587, -990, 240, 160)));
        let invalid = RegionRect { x: -1.0, ..rect };
        assert_eq!(physical_region(&invalid, tauri::PhysicalPosition::new(0, 0), tauri::PhysicalSize::new(1920, 1040)), None);
    }

    #[test]
    fn viewport_rect_maps_once_to_two_hundred_percent_physical_pixels() {
        let rect = RegionRect { x: 100.0, y: 50.0, width: 240.0, height: 160.0, viewport_width: 1440.0, viewport_height: 850.0 };
        assert_eq!(physical_region(&rect, tauri::PhysicalPosition::new(0, 0), tauri::PhysicalSize::new(2880, 1700)), Some((200, 100, 480, 320)));
    }

    #[test]
    fn viewport_rect_at_two_hundred_percent_uses_origin_and_outward_rounding() {
        let rect = RegionRect { x: 10.25, y: 20.25, width: 240.5, height: 160.25, viewport_width: 1440.0, viewport_height: 850.0 };
        assert_eq!(physical_region(&rect, tauri::PhysicalPosition::new(-1001, 37), tauri::PhysicalSize::new(2880, 1700)), Some((-981, 77, 482, 321)));
    }
}

#[tauri::command]
fn pet_pack_assets(window: WebviewWindow) -> Result<pet_pack::ActivePetPack, String> {
    if window.label() != "pet" {
        return Err("不允许的窗口".into());
    }
    let packs = window
        .app_handle()
        .path()
        .app_data_dir()
        .map_err(|_| "应用数据目录不可用")?
        .join("pet-packs");
    pet_pack::active_pack(&packs).map_err(|error| match error {
        pet_pack::PetPackError::LimitExceeded => "资源包无法安全导入".into(),
        pet_pack::PetPackError::Io => "当前资源包不可用".into(),
        _ => "资源包不符合规范".into(),
    })
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct RegionRect {
    x: f64,
    y: f64,
    width: f64,
    height: f64,
    viewport_width: f64,
    viewport_height: f64,
}

fn physical_region(rect: &RegionRect, position: tauri::PhysicalPosition<i32>, size: tauri::PhysicalSize<u32>) -> Option<(i32, i32, u32, u32)> {
    if !(rect.viewport_width.is_finite() && rect.viewport_height.is_finite() && rect.x.is_finite() && rect.y.is_finite() && rect.width.is_finite() && rect.height.is_finite())
        || rect.viewport_width <= 0.0 || rect.viewport_height <= 0.0 || rect.x < 0.0 || rect.y < 0.0
        || rect.width < 12.0 || rect.height < 12.0 || rect.x + rect.width > rect.viewport_width || rect.y + rect.height > rect.viewport_height {
        return None;
    }
    let scale_x = f64::from(size.width) / rect.viewport_width;
    let scale_y = f64::from(size.height) / rect.viewport_height;
    let left = (f64::from(position.x) + rect.x * scale_x).floor();
    let top = (f64::from(position.y) + rect.y * scale_y).floor();
    let right = (f64::from(position.x) + (rect.x + rect.width) * scale_x).ceil();
    let bottom = (f64::from(position.y) + (rect.y + rect.height) * scale_y).ceil();
    let width = right - left;
    let height = bottom - top;
    if width <= 0.0 || height <= 0.0 || width * height > 16_777_216.0 { return None; }
    Some((left as i32, top as i32, width as u32, height as u32))
}

#[cfg(target_os = "macos")]
unsafe extern "C" {
    fn yonda_region_capture(x: i32, y: i32, width: i32, height: i32) -> *mut c_char;
    fn yonda_region_screen_capture_authorized() -> i32;
    fn yonda_region_request_screen_capture_access() -> i32;
    fn yonda_region_source_application() -> *mut c_char;
    fn yonda_region_watch_application_switch(callback: extern "C" fn());
    fn yonda_region_stop_application_switch_watch();
    fn yonda_region_watch_display_change(callback: extern "C" fn());
    fn yonda_region_stop_display_change_watch();
}

#[cfg(any(target_os = "macos", target_os = "windows"))]
static REGION_PREVIEW_APP: OnceLock<tauri::AppHandle> = OnceLock::new();
#[cfg(target_os = "windows")]
static REGION_DISPLAY_WATCH_GENERATION: AtomicU64 = AtomicU64::new(0);

#[cfg(target_os = "macos")]
extern "C" fn clear_region_preview_after_application_switch() {
    if let Some(app) = REGION_PREVIEW_APP.get() {
        let capturing = app
            .state::<PreviewState>()
            .0
            .lock()
            .is_ok_and(|session| {
                !should_clear_region_after_application_switch(session.snapshot().0)
            });
        if capturing {
            return;
        }
        let app = app.clone();
        std::thread::spawn(move || {
            let _ = clear_region_preview(&app, Some("app-switch"), None);
        });
    }
}

#[cfg(target_os = "macos")]
fn watch_region_application_switch() {
    unsafe {
        yonda_region_watch_application_switch(clear_region_preview_after_application_switch);
    }
}

#[cfg(target_os = "macos")]
fn stop_region_application_switch_watch() {
    unsafe {
        yonda_region_stop_application_switch_watch();
    }
}

#[cfg(target_os = "macos")]
extern "C" fn clear_region_preview_after_display_change() {
    if let Some(app) = REGION_PREVIEW_APP.get() {
        let app = app.clone();
        std::thread::spawn(move || {
            let _ = clear_region_preview(&app, Some("display-change"), None);
        });
    }
}

#[cfg(target_os = "macos")]
fn watch_region_display_change() {
    unsafe {
        yonda_region_watch_display_change(clear_region_preview_after_display_change);
    }
}

#[cfg(target_os = "macos")]
fn stop_region_display_change_watch() {
    unsafe {
        yonda_region_stop_display_change_watch();
    }
}

#[cfg(not(target_os = "macos"))]
fn watch_region_application_switch() {}

#[cfg(not(target_os = "macos"))]
fn stop_region_application_switch_watch() {}

#[cfg(target_os = "windows")]
fn windows_display_signature(app: &tauri::AppHandle) -> Option<Vec<(i32, i32, u32, u32, u64)>> {
    let window = app.get_webview_window("region-preview")?;
    let mut signature = window.available_monitors().ok()?.into_iter().map(|monitor| {
        let position = monitor.position();
        let size = monitor.size();
        (position.x, position.y, size.width, size.height, monitor.scale_factor().to_bits())
    }).collect::<Vec<_>>();
    signature.sort_unstable();
    Some(signature)
}

#[cfg(target_os = "windows")]
fn watch_region_display_change() {
    let generation = REGION_DISPLAY_WATCH_GENERATION.fetch_add(1, Ordering::SeqCst).wrapping_add(1);
    let Some(app) = REGION_PREVIEW_APP.get().cloned() else { return; };
    let Some(initial) = windows_display_signature(&app) else { return; };
    std::thread::spawn(move || loop {
        std::thread::sleep(std::time::Duration::from_millis(250));
        if REGION_DISPLAY_WATCH_GENERATION.load(Ordering::SeqCst) != generation { return; }
        if windows_display_signature(&app).as_ref() != Some(&initial) {
            REGION_DISPLAY_WATCH_GENERATION.fetch_add(1, Ordering::SeqCst);
            let _ = clear_region_preview(&app, Some("display-change"), None);
            return;
        }
    });
}

#[cfg(target_os = "windows")]
fn stop_region_display_change_watch() { REGION_DISPLAY_WATCH_GENERATION.fetch_add(1, Ordering::SeqCst); }

#[cfg(not(any(target_os = "macos", target_os = "windows")))]
fn watch_region_display_change() {}

#[cfg(not(any(target_os = "macos", target_os = "windows")))]
fn stop_region_display_change_watch() {}

fn preview_error(error: &str) -> String {
    error.into()
}

fn capture_failure(preview: &PreviewState, generation: u64, error: &str) -> Result<String, String> {
    let mut session = preview.0.lock().map_err(|_| "preview-unavailable")?;
    if session.generation() != generation || session.snapshot().0 != yonder_application::region_preview::Phase::Capturing {
        return Err("capture-stale".into());
    }
    session.review_without_image().map_err(|_| "preview-invalid-state")?;
    Err(error.into())
}


fn capture_success(preview: &PreviewState, generation: u64, image: String) -> Result<String, String> {
    let mut session = preview.0.lock().map_err(|_| "preview-unavailable")?;
    if session.generation() != generation
        || session.snapshot().0 != yonder_application::region_preview::Phase::Capturing
    {
        return Err("capture-stale".into());
    }
    match session.review(image) {
        Ok(image) => Ok(image),
        Err(yonder_application::region_preview::Error::ImageTooLarge) => {
            Err("capture-too-large".into())
        }
        Err(_) => Err("capture-failed".into()),
    }
}

#[cfg(target_os = "macos")]
fn current_source_application() -> Option<String> {
    unsafe {
        let raw = yonda_region_source_application();
        if raw.is_null() {
            return None;
        }
        let value = CStr::from_ptr(raw).to_string_lossy().into_owned();
        yonda_region_free(raw.cast());
        Some(value)
    }
}

#[cfg(not(target_os = "macos"))]
fn current_source_application() -> Option<String> {
    None
}

fn display_region_preview(
    app: &tauri::AppHandle,
    preview_state: &PreviewState,
) -> Result<(), String> {
    let pet = app.get_webview_window("pet").ok_or("小龙不可用")?;
    let preview = app
        .get_webview_window("region-preview")
        .ok_or("圈选窗口不可用")?;
    let source = preview_state
        .0
        .lock()
        .map_err(|_| preview_error("preview-unavailable"))?
        .source_application()
        .unwrap_or("当前桌面")
        .to_owned();
    let source =
        serde_json::to_string(&source).map_err(|_| preview_error("preview-unavailable"))?;
    let monitor = pet
        .current_monitor()
        .map_err(|_| "屏幕不可用")?
        .or(pet.primary_monitor().map_err(|_| "屏幕不可用")?)
        .ok_or("屏幕不可用")?;
    let area = monitor.work_area();
    let result = preview.set_title(REGION_PREVIEW_TITLE).and_then(|_| preview.set_position(area.position)).and_then(|_| preview.set_size(area.size))
        .and_then(|_| preview.eval(&format!("window.dispatchEvent(new CustomEvent('yonda-region-open',{{detail:{{sourceApplication:{source}}}}}))"))).and_then(|_| preview.show())
        .map_err(|_| { preview_state.0.lock().ok().map(|mut session| session.clear()); preview_error("preview-unavailable") });
    if result.is_ok() {
        let _ = preview.set_focus();
        watch_region_application_switch();
        watch_region_display_change();
    }
    result
}

fn show_region_preview(app: &tauri::AppHandle, preview_state: &PreviewState) -> Result<(), String> {
    preview_state
        .0
        .lock()
        .map_err(|_| preview_error("preview-unavailable"))?
        .begin(current_source_application())
        .map_err(|_| preview_error("preview-busy"))?;
    display_region_preview(app, preview_state)
}

async fn pause_for_region(state: Arc<Mutex<Option<TaskHost>>>) -> Result<(), String> {
    tauri::async_runtime::spawn_blocking(move || {
        state
            .lock()
            .map_err(|_| "desktop-stop-unconfirmed".to_owned())?
            .as_mut()
            .ok_or("desktop-stop-unconfirmed".to_owned())?
            .pause_desktop_for_user()
            .map(|_| ())
            .map_err(|_| "desktop-stop-unconfirmed".to_owned())
    })
    .await
    .map_err(|_| "desktop-stop-unconfirmed".to_owned())?
}

#[tauri::command]
async fn region_preview_open(
    window: WebviewWindow,
    state: State<'_, TaskState>,
    preview: State<'_, PreviewState>,
) -> Result<(), String> {
    if window.label() != "pet" {
        return Err("不允许的窗口".into());
    }
    pause_for_region(Arc::clone(&state.0)).await?;
    show_region_preview(window.app_handle(), &preview)
}

#[tauri::command]
fn region_preview_hide_for_capture(
    window: WebviewWindow,
    preview: State<'_, PreviewState>,
) -> Result<(), String> {
    if window.label() != "region-preview" {
        return Err("不允许的窗口".into());
    }
    let mut session = preview.0.lock().map_err(|_| "preview-unavailable")?;
    session.capture().map_err(|_| "preview-invalid-state")?;
    if window.hide().is_err() {
        session.clear();
        return Err("圈选窗口关闭失败".into());
    }
    Ok(())
}

#[tauri::command]
fn clear_region_preview(
    app: &tauri::AppHandle,
    reason: Option<&str>,
    event_at_ms: Option<u64>,
) -> Result<(), String> {
    stop_region_application_switch_watch();
    stop_region_display_change_watch();
    app.state::<voice_input::VoiceRuntime>()
        .cancel(voice_input::VoiceTarget::Region);
    app.state::<yonder_desktop::voice_reply::VoiceReplyRuntime>().stop();
    let window = app
        .get_webview_window("region-preview")
        .ok_or("圈选窗口不可用")?;
    let preview = app.state::<PreviewState>();
    let mut session = preview.0.lock().map_err(|_| "preview-unavailable")?;
    if session.snapshot().0 == yonder_application::region_preview::Phase::Idle
        && !window.is_visible().unwrap_or(false)
    {
        return Ok(());
    }
    session.clear();
    let result = window
        .eval("window.dispatchEvent(new Event('yonda-region-clear'))")
        .and_then(|_| window.hide())
        .and_then(|_| {
            let title = region_preview_clean_title(reason, event_at_ms);
            window.set_title(&title)
        })
        .map_err(|_| "preview-unavailable".into());
    drop(session);
    result
}

#[tauri::command]
fn region_preview_close(
    window: WebviewWindow,
    reason: Option<String>,
    event_at_ms: Option<u64>,
) -> Result<(), String> {
    if window.label() != "region-preview" {
        return Err("不允许的窗口".into());
    }
    clear_region_preview(window.app_handle(), reason.as_deref(), event_at_ms)
}

#[tauri::command]
async fn region_preview_reselect(
    window: WebviewWindow,
    state: State<'_, TaskState>,
    preview: State<'_, PreviewState>,
    voice: State<'_, voice_input::VoiceRuntime>,
) -> Result<(), String> {
    if window.label() != "region-preview" {
        return Err("不允许的窗口".into());
    }
    voice.cancel(voice_input::VoiceTarget::Region);
    pause_for_region(Arc::clone(&state.0)).await?;
    {
        let mut session = preview.0.lock().map_err(|_| "preview-unavailable")?;
        if session.snapshot().0 == yonder_application::region_preview::Phase::Idle {
            session
                .begin(current_source_application())
                .map_err(|_| "preview-busy")?;
        } else {
            session.reselect().map_err(|_| "preview-invalid-state")?;
        }
    }
    display_region_preview(window.app_handle(), &preview)
}

#[cfg(target_os = "macos")]
fn capture_region_image(x: i32, y: i32, width: i32, height: i32) -> Result<String, String> {
    unsafe {
        if yonda_region_screen_capture_authorized() == 0
            && yonda_region_request_screen_capture_access() == 0
        {
            return Err("permission-required".into());
        }
        let raw = yonda_region_capture(x, y, width, height);
        if raw.is_null() {
            return Err("capture-failed".into());
        }
        let image = CStr::from_ptr(raw).to_string_lossy().into_owned();
        yonda_region_free(raw.cast());
        if image.is_empty() {
            return Err("截图不可用".into());
        }
        Ok(image)
    }
}

#[tauri::command]
async fn region_preview_capture(window: WebviewWindow, rect: RegionRect, preview: State<'_, PreviewState>) -> Result<String, String> {
    if window.label() != "region-preview" { return Err("不允许的窗口".into()); }
    let generation = {
        let session = preview.0.lock().map_err(|_| "preview-unavailable")?;
        if session.snapshot().0 != yonder_application::region_preview::Phase::Capturing { return Err("preview-invalid-state".into()); }
        session.generation()
    };
    // 选择层在调用本命令前已经隐藏；Windows 对隐藏窗口可能不再返回
    // current_monitor。窗口本身仍固定在目标显示器的 work area，因此以其
    // 物理位置和尺寸换算选区，既保留负坐标，也避免错误回退到主显示器。
    let area_position = match window.outer_position() {
        Ok(position) => position,
        Err(_) => return capture_failure(&preview, generation, "capture-failed"),
    };
    let area_size = match window.outer_size() {
        Ok(size) => size,
        Err(_) => return capture_failure(&preview, generation, "capture-failed"),
    };
    let Some((x, y, width, height)) = physical_region(&rect, area_position, area_size) else {
        return capture_failure(&preview, generation, "capture-failed");
    };
    #[cfg(target_os = "macos")]
    { let scale = match window.scale_factor() {
        Ok(scale) => scale,
        Err(_) => return capture_failure(&preview, generation, "capture-failed"),
      };
      let captured = match tokio::task::spawn_blocking(move || capture_region_image((f64::from(x) / scale).round() as i32, (f64::from(y) / scale).round() as i32, (f64::from(width) / scale).round() as i32, (f64::from(height) / scale).round() as i32)).await {
        Ok(captured) => captured,
        Err(_) => return capture_failure(&preview, generation, "capture-failed"),
      };
      match captured {
        Ok(image) => capture_success(&preview, generation, image),
        Err(_) => capture_failure(&preview, generation, "permission-required")
      }
    }
    #[cfg(target_os = "windows")]
    {
      let captured = tokio::task::spawn_blocking(move || {
          let capture = region_capture_windows::capture_region(x, y, width, height)?;
          let png = region_capture_windows::encode_png(&capture)?;
          Ok::<_, region_capture_windows::CaptureError>(base64::engine::general_purpose::STANDARD.encode(png))
      }).await;
      let image = match captured {
          Ok(Ok(image)) => image,
          Ok(Err(error)) => return capture_failure(&preview, generation, error.code()),
          Err(_) => return capture_failure(&preview, generation, "capture-failed"),
      };
      capture_success(&preview, generation, image)
    }
    #[cfg(not(any(target_os = "macos", target_os = "windows")))]
    { let _ = (x, y, width, height); capture_failure(&preview, generation, "capture-unsupported") }
}

#[derive(serde::Serialize)]
#[serde(rename_all = "camelCase")]
struct RegionSubmitResult {
    status: &'static str,
    input_id: Option<String>,
    reply_expected: bool,
}

#[tauri::command]
fn region_reply_dismiss(
    window: WebviewWindow,
    input_id: String,
    hub: State<'_, yonder_desktop::agent_input::AgentInputHub>,
    voice_reply: State<'_, yonder_desktop::voice_reply::VoiceReplyRuntime>,
) -> Result<(), String> {
    if window.label() != "region-preview" {
        return Err("不允许的窗口".into());
    }
    hub.dismiss_reply(&input_id);
    voice_reply.stop();
    Ok(())
}

#[tauri::command]
async fn region_preview_submit(
    window: WebviewWindow,
    question: String,
    preview: State<'_, PreviewState>,
    hub: State<'_, yonder_desktop::agent_input::AgentInputHub>,
) -> Result<RegionSubmitResult, String> {
    if window.label() != "region-preview" {
        return Err("不允许的窗口".into());
    }
    let image = preview
        .0
        .lock()
        .map_err(|_| "preview-unavailable")?
        .begin_submission()
        .map_err(|_| "preview-invalid-state")?;
    let hub = hub.inner().clone();
    let outcome = tauri::async_runtime::spawn_blocking(move || match image {
        Some(image) => hub.deliver_selection(&question, &image),
        None => hub.deliver_selection_text(&question),
    })
    .await;
    let delivery = match outcome {
        Ok(Ok(delivery)) => delivery,
        Ok(Err(error)) => {
            preview.0.lock().map_err(|_| "preview-unavailable")?.submission_failed().map_err(|_| "preview-invalid-state")?;
            return Err(match error {
                "当前Agent不支持截图提问" => "attachment-unsupported",
                "当前没有可接收输入的Agent" => "agent-unavailable",
                "截图数据无效" => "attachment-invalid",
                "截图超过Agent附件上限" => "attachment-too-large",
                "当前仍有Agent回复进行中" => "reply-busy",
                _ => "delivery-unavailable",
            }.into());
        }
        Err(_) => {
            preview.0.lock().map_err(|_| "preview-unavailable")?.submission_failed().map_err(|_| "preview-invalid-state")?;
            return Err("delivery-unavailable".into());
        }
    };
    if delivery.outcome == yonder_application::agent_input::DeliveryOutcome::Accepted {
        preview.0.lock().map_err(|_| "preview-unavailable")?.clear();
        stop_region_application_switch_watch();
        stop_region_display_change_watch();
    } else {
        preview.0.lock().map_err(|_| "preview-unavailable")?.submission_failed().map_err(|_| "preview-invalid-state")?;
    }
    Ok(RegionSubmitResult {
            status: match delivery.outcome {
                yonder_application::agent_input::DeliveryOutcome::Accepted => "accepted",
                yonder_application::agent_input::DeliveryOutcome::Rejected => "rejected",
                yonder_application::agent_input::DeliveryOutcome::Unknown => "unknown",
            },
            input_id: Some(delivery.input_id),
            reply_expected: delivery.reply_expected,
    })
}

#[tauri::command]
fn region_preview_text_only(
    window: WebviewWindow,
    preview: State<'_, PreviewState>,
) -> Result<(), String> {
    if window.label() != "region-preview" {
        return Err("不允许的窗口".into());
    }
    preview
        .0
        .lock()
        .map_err(|_| "preview-unavailable")?
        .review_without_image()
        .map_err(|_| "preview-invalid-state".into())
}

#[tauri::command]
fn region_preview_show_review(
    window: WebviewWindow,
    rect: RegionRect,
    has_image: bool,
) -> Result<(), String> {
    if window.label() != "region-preview" {
        return Err("不允许的窗口".into());
    }
    let monitor = window
        .current_monitor()
        .map_err(|_| "屏幕不可用")?
        .or(window.primary_monitor().map_err(|_| "屏幕不可用")?)
        .ok_or("屏幕不可用")?;
    let area = monitor.work_area();
    let scale = monitor.scale_factor();
    let physical_size = tauri::PhysicalSize::new(
        (440.0 * scale).round() as u32,
        ((if has_image { 560.0 } else { 350.0 }) * scale).round() as u32,
    );
    let x = (f64::from(area.position.x)
        + rect.x * f64::from(area.size.width) / rect.viewport_width
        + 12.0)
        .round() as i32;
    let y = (f64::from(area.position.y)
        + rect.y * f64::from(area.size.height) / rect.viewport_height
        + 12.0)
        .round() as i32;
    let max_x = area
        .position
        .x
        .saturating_add(area.size.width.saturating_sub(physical_size.width) as i32);
    let max_y = area
        .position
        .y
        .saturating_add(area.size.height.saturating_sub(physical_size.height) as i32);
    window
        .set_size(physical_size)
        .and_then(|_| {
            window.set_position(tauri::PhysicalPosition::new(
                x.clamp(area.position.x, max_x),
                y.clamp(area.position.y, max_y),
            ))
        })
        .and_then(|_| window.show())
        .and_then(|_| window.set_focus())
        .map_err(|_| "确认卡打开失败".into())
}

fn show_region_feedback(app: &tauri::AppHandle, preview: &PreviewState, error: &str) {
    stop_region_application_switch_watch();
    stop_region_display_change_watch();
    preview.0.lock().ok().map(|mut session| session.clear());
    if let Some(window) = app.get_webview_window("region-preview") {
        let message =
            serde_json::to_string(error).unwrap_or_else(|_| "\"preview-unavailable\"".into());
        let _ = window.set_title(REGION_PREVIEW_TITLE).and_then(|_| window.set_size(tauri::LogicalSize::new(440.0, 240.0))).and_then(|_| window.eval(&format!("window.dispatchEvent(new CustomEvent('yonda-region-error',{{detail:{message}}}))"))).and_then(|_| window.show());
    }
}

#[cfg(target_os = "macos")]
unsafe extern "C" {
    fn yonda_region_free(pointer: *mut std::ffi::c_void);
}

#[tauri::command]
fn pet_is_visible(window: WebviewWindow) -> Result<bool, String> {
    if window.label() != "pet" {
        return Err("不允许的窗口".into());
    }
    Ok(window.is_visible().map_err(|_| "可见性不可用")?
        && !window.is_minimized().map_err(|_| "可见性不可用")?)
}

#[tauri::command]
async fn pet_task_state(
    window: WebviewWindow,
    state: State<'_, TaskState>,
) -> Result<(bool, &'static str, Option<String>), String> {
    if window.label() != "pet" {
        return Err("不允许的窗口".into());
    }
    let host = Arc::clone(&state.0);
    tauri::async_runtime::spawn_blocking(move || {
        host.lock()
            .map_err(|_| "任务状态不可用")?
            .as_mut()
            .ok_or("任务状态不可用")?
            .presentation()
            .map_err(|_| "任务状态不可用".to_owned())
    })
    .await
    .map_err(|_| "任务状态查询中断".to_owned())?
}

#[tauri::command]
fn pet_agent_connected(
    window: WebviewWindow,
    hub: State<'_, yonder_desktop::agent_input::AgentInputHub>,
) -> Result<yonder_desktop::agent_input::AgentConnectionPresence, String> {
    if window.label() != "pet" {
        return Err("不允许的窗口".into());
    }
    Ok(hub.presence())
}

fn show_menu(app: &tauri::AppHandle) -> Result<(), String> {
    let pet = app.get_webview_window("pet").ok_or("小龙不可用")?;
    yonder_desktop::show_task_space_near_pet(&pet)
}

fn show_voice_input(app: &tauri::AppHandle) -> Result<(), String> {
    let pet = app.get_webview_window("pet").ok_or("小龙不可用")?;
    let card = app
        .get_webview_window("voice-input")
        .ok_or("语音卡不可用")?;
    let _ = app
        .get_webview_window("task-space")
        .map(|window| window.hide());
    let monitor = pet
        .current_monitor()
        .map_err(|_| "屏幕不可用")?
        .or(pet.primary_monitor().map_err(|_| "屏幕不可用")?)
        .ok_or("屏幕不可用")?;
    let area = monitor.work_area();
    let position = pet.outer_position().map_err(|_| "位置不可用")?;
    let pet_size = pet.outer_size().map_err(|_| "尺寸不可用")?;
    let size = card.outer_size().map_err(|_| "语音卡尺寸不可用")?;
    let gap = (8.0 * monitor.scale_factor()) as i32;
    let right = position.x + pet_size.width as i32 + gap;
    let x = if i64::from(right) + i64::from(size.width)
        <= i64::from(area.position.x) + i64::from(area.size.width)
    {
        right
    } else {
        position.x - size.width as i32 - gap
    };
    let max_y = area
        .position
        .y
        .saturating_add(area.size.height.saturating_sub(size.height) as i32);
    card.set_position(tauri::PhysicalPosition::new(
        x,
        position.y.clamp(area.position.y, max_y),
    ))
    .and_then(|_| card.show())
    .and_then(|_| card.set_focus())
    .and_then(|_| card.eval("window.dispatchEvent(new Event('yonda-voice-open'))"))
    .map_err(|_| "语音卡打开失败".into())
}

fn show_jev_settings(app: &tauri::AppHandle) -> Result<(), String> {
    let settings = app
        .get_webview_window("jev-settings")
        .ok_or("Jev 设置窗口不可用")?;
    settings
        .show()
        .and_then(|_| settings.set_focus())
        .and_then(|_| settings.eval("window.dispatchEvent(new Event('yonda-jev-open'))"))
        .map_err(|_| "Jev 设置窗口打开失败".into())
}

fn show_agent_settings(app: &tauri::AppHandle) -> Result<(), String> {
    let settings = app
        .get_webview_window("agent-settings")
        .ok_or("Agent管理窗口不可用")?;
    settings
        .show()
        .and_then(|_| settings.set_focus())
        .and_then(|_| settings.eval("window.dispatchEvent(new Event('yonda-agent-open'))"))
        .map_err(|_| "Agent管理窗口打开失败".into())
}

fn unix_now_ms() -> Result<u64, String> {
    u64::try_from(
        std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .map_err(|_| "系统时间不可用")?
            .as_millis(),
    )
    .map_err(|_| "系统时间不可用".to_owned())
}

#[tauri::command]
fn voice_input_open(
    window: WebviewWindow,
    state: State<'_, voice_input::VoiceRuntime>,
    voice_reply: State<'_, yonder_desktop::voice_reply::VoiceReplyRuntime>,
) -> Result<(), String> {
    if window.label() != "pet" {
        return Err("不允许的窗口".into());
    }
    voice_reply.stop();
    show_voice_input(window.app_handle())?;
    state.start(voice_input::VoiceTarget::Direct)
}

#[tauri::command]
fn voice_input_start(
    window: WebviewWindow,
    state: State<'_, voice_input::VoiceRuntime>,
    voice_reply: State<'_, yonder_desktop::voice_reply::VoiceReplyRuntime>,
) -> Result<(), String> {
    if window.label() != "voice-input" {
        return Err("不允许的窗口".into());
    }
    voice_reply.stop();
    state.start(voice_input::VoiceTarget::Direct)
}

#[tauri::command]
fn voice_input_stop(
    window: WebviewWindow,
    state: State<'_, voice_input::VoiceRuntime>,
) -> Result<(), String> {
    if window.label() != "voice-input" {
        return Err("不允许的窗口".into());
    }
    state.stop(voice_input::VoiceTarget::Direct)
}

#[tauri::command]
fn voice_input_close(
    window: WebviewWindow,
    state: State<'_, voice_input::VoiceRuntime>,
) -> Result<(), String> {
    if window.label() != "voice-input" {
        return Err("不允许的窗口".into());
    }
    state.cancel(voice_input::VoiceTarget::Direct);
    window.hide().map_err(|_| "语音卡关闭失败".into())
}

#[tauri::command]
fn region_voice_start(
    window: WebviewWindow,
    state: State<'_, voice_input::VoiceRuntime>,
    voice_reply: State<'_, yonder_desktop::voice_reply::VoiceReplyRuntime>,
) -> Result<(), String> {
    if window.label() != "region-preview" {
        return Err("不允许的窗口".into());
    }
    voice_reply.stop();
    state.start(voice_input::VoiceTarget::Region)
}

#[tauri::command]
fn region_voice_stop(
    window: WebviewWindow,
    state: State<'_, voice_input::VoiceRuntime>,
) -> Result<(), String> {
    if window.label() != "region-preview" {
        return Err("不允许的窗口".into());
    }
    state.stop(voice_input::VoiceTarget::Region)
}

#[tauri::command]
fn voice_input_phase(
    window: WebviewWindow,
    state: State<'_, voice_input::VoiceRuntime>,
) -> Result<&'static str, String> {
    if window.label() != "voice-input" {
        return Err("不允许的窗口".into());
    }
    Ok(state.phase())
}

#[tauri::command]
async fn task_menu_show(
    window: WebviewWindow,
    state: State<'_, TaskState>,
) -> Result<bool, String> {
    let (has_tasks, _, _) = pet_task_state(window.clone(), state).await?;
    if !has_tasks {
        return Ok(false);
    }
    show_menu(window.app_handle())?;
    Ok(true)
}

#[tauri::command]
fn task_menu_hide(window: WebviewWindow) -> Result<(), String> {
    if window.label() != "pet" {
        return Err("不允许的窗口".into());
    }
    window
        .app_handle()
        .get_webview_window("task-space")
        .ok_or("任务菜单不可用")?
        .hide()
        .map_err(|_| "菜单收起失败".into())
}

#[tauri::command]
fn task_menu_close(window: WebviewWindow) -> Result<(), String> {
    if window.label() != "task-space" {
        return Err("不允许的窗口".into());
    }
    window.hide().map_err(|_| "菜单收起失败".into())
}

#[tauri::command]
async fn task_query(
    window: WebviewWindow,
    state: State<'_, TaskState>,
    request: String,
) -> Result<String, String> {
    if window.label() != "task-space" {
        return Err("不允许的窗口".into());
    }
    if yonder_application::gateway::is_takeover_request(request.as_bytes()) {
        return Err("接管必须使用本地用户入口".into());
    }
    let host = Arc::clone(&state.0);
    let response = tauri::async_runtime::spawn_blocking(move || {
        let mut host = host.lock().map_err(|_| "任务存储不可用")?;
        let host = host.as_mut().ok_or("任务存储未就绪，请退出后重试")?;
        let now = std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .map_err(|_| "系统时间不可用")?
            .as_millis();
        let response = host
            .query(
                request.as_bytes(),
                u64::try_from(now).map_err(|_| "系统时间不可用")?,
            )
            .map_err(|_| "任务读取失败")?;
        let response = String::from_utf8(response).map_err(|_| "任务响应不可用".to_owned())?;
        Ok::<_, String>(response)
    })
    .await
    .map_err(|_| "任务查询中断".to_owned())??;
    if let Some(task_id) = yonder_application::gateway::terminal_task_id(response.as_bytes()) {
        let hub = window.app_handle().state::<yonder_desktop::CuaControlHub>();
        if hub.finish(&task_id) || hub.presentation().is_none() {
            if let Some(control) = window.app_handle().get_webview_window("cua-control") {
                let _ = control.hide();
            }
        }
    }
    Ok(response)
}

#[tauri::command]
async fn user_takeover(
    window: WebviewWindow,
    state: State<'_, TaskState>,
    task_id: String,
    expected_sequence: String,
) -> Result<String, String> {
    if window.label() != "task-space" {
        return Err("不允许的窗口".into());
    }
    let expected = expected_sequence
        .parse::<u64>()
        .map_err(|_| "任务序号不可用")?;
    let host = Arc::clone(&state.0);
    let pet = window.app_handle().get_webview_window("pet");
    let (response, presentation) = tauri::async_runtime::spawn_blocking(move || {
        let now = u64::try_from(
            std::time::SystemTime::now()
                .duration_since(std::time::UNIX_EPOCH)
                .map_err(|_| "系统时间不可用")?
                .as_millis(),
        )
        .map_err(|_| "系统时间不可用")?;
        let mut host = host.lock().map_err(|_| "任务存储不可用")?;
        let host = host.as_mut().ok_or("任务存储未就绪，请退出后重试")?;
        let response = String::from_utf8(
            host.user_takeover(&task_id, expected, now)
                .map_err(|_| "接管失败")?,
        )
        .map_err(|_| "任务响应不可用")?;
        Ok::<_, String>((response, host.presentation().ok()))
    })
    .await
    .map_err(|_| "接管中断".to_owned())??;
    if let (Some(pet), Some((has_tasks, task_state, step_label))) = (pet, presentation) {
        yonder_desktop::emit_pet_presentation(&pet, has_tasks, task_state, step_label.as_deref());
    }
    Ok(response)
}

#[tauri::command]
async fn cua_control_takeover(
    window: WebviewWindow,
    state: State<'_, TaskState>,
    hub: State<'_, yonder_desktop::CuaControlHub>,
    task_id: String,
) -> Result<&'static str, String> {
    if window.label() != "cua-control" {
        return Err("不允许的窗口".into());
    }
    if !hub.request_takeover(&task_id) {
        return Err("当前没有可接管的 CUA 操作".into());
    }
    let host = Arc::clone(&state.0);
    let hub = hub.inner().clone();
    let claimed_hub = hub.clone();
    let claimed_task_id = task_id.clone();
    let result = tauri::async_runtime::spawn_blocking(move || {
        let mut host = host.lock().map_err(|_| "任务存储不可用")?;
        let host = host.as_mut().ok_or("任务存储未就绪，请退出后重试")?;
        if !claimed_hub.take_takeover_requested(&claimed_task_id) {
            return Err("接管请求已失效");
        }
        let now = u64::try_from(
            std::time::SystemTime::now()
                .duration_since(std::time::UNIX_EPOCH)
                .map_err(|_| "系统时间不可用")?
                .as_millis(),
        )
        .map_err(|_| "系统时间不可用")?;
        host.user_takeover_current(&claimed_task_id, now)
            .map_err(|_| "未能安全停止")?;
        Ok::<_, &'static str>(host.presentation().ok())
    })
    .await
    .map_err(|_| "接管中断".to_owned())
    .and_then(|value| value.map_err(str::to_owned));
    match result {
        Ok(presentation) => {
            hub.finish(&task_id);
            let _=window.eval("window.dispatchEvent(new CustomEvent('yonda-cua-control-result',{detail:'taken-over'}))");
            let _ = window.hide();
            if let (Some(pet), Some((has_tasks, task_state, step_label))) =
                (window.app_handle().get_webview_window("pet"), presentation)
            {
                yonder_desktop::emit_pet_presentation(
                    &pet,
                    has_tasks,
                    task_state,
                    step_label.as_deref(),
                );
            }
            Ok("accepted")
        }
        Err(error) => {
            let _=window.eval("window.dispatchEvent(new CustomEvent('yonda-cua-control-result',{detail:'failed'}))");
            Err(error)
        }
    }
}

#[tauri::command]
fn cua_control_presentation(
    window: WebviewWindow,
    hub: State<'_, yonder_desktop::CuaControlHub>,
) -> Result<yonder_desktop::CuaControlPresentation, String> {
    if window.label() != "cua-control" {
        return Err("不允许的窗口".into());
    }
    hub.presentation()
        .ok_or_else(|| "当前没有可展示的 CUA 步骤".into())
}

#[tauri::command]
async fn cua_intent_confirmation(
    window: WebviewWindow,
    state: State<'_, TaskState>,
    task_id: String,
) -> Result<Option<CuaIntentPreviewView>, String> {
    if window.label() != "cua-control" {
        return Err("不允许的窗口".into());
    }
    let host = Arc::clone(&state.0);
    tauri::async_runtime::spawn_blocking(move || {
        let now = unix_now_ms()?;
        let mut host = host.lock().map_err(|_| "任务存储不可用")?;
        let host = host.as_mut().ok_or("任务存储未就绪")?;
        let Some(summary) = host
            .list_cua_intents(&task_id, now)
            .map_err(|_| "发送确认不可用".to_owned())?
            .into_iter()
            .find(|value| {
                value.state == yonder_application::cua_intent::CuaIntentState::AwaitingUser
            })
        else {
            return Ok(None);
        };
        host.preview_cua_intent(&task_id, &summary.intent_ref, now)
            .map(cua_intent_preview_view)
            .map(Some)
            .map_err(|_| "发送确认预览不可用".to_owned())
    })
    .await
    .map_err(|_| "发送确认读取中断".to_owned())?
}

#[tauri::command]
async fn cua_intent_approve(
    window: WebviewWindow,
    state: State<'_, TaskState>,
    input_hub: State<'_, yonder_desktop::agent_input::AgentInputHub>,
    cua_hub: State<'_, yonder_desktop::CuaControlHub>,
    task_id: String,
    intent_ref: String,
) -> Result<(), String> {
    if window.label() != "cua-control" {
        return Err("不允许的窗口".into());
    }
    let host = Arc::clone(&state.0);
    let outcome=tauri::async_runtime::spawn_blocking(move || {
        let now = unix_now_ms()?;
        let mut host = host.lock().map_err(|_| "任务存储不可用")?;
        let host=host.as_mut().ok_or("任务存储未就绪")?;
        host
            .approve_cua_intent(&task_id, &intent_ref, now)
            .map_err(|_| "发送批准失败".to_owned())?;
        host.resume_approved_cua_intent(&task_id,&intent_ref,now)
            .map_err(|_| "发送批准后自动执行失败".to_owned())
    })
    .await
    .map_err(|_| "发送批准中断".to_owned())??;
    if outcome.disposition=="awaiting-goal-verification"{
        let state=match input_hub.deliver_goal_verification(&outcome.owner_agent_id,&outcome.task_id,&outcome.sequence){
            Ok(yonder_application::agent_input::DeliveryOutcome::Accepted)=>"accepted",
            Err("任务归属Agent未连接")=>"missing",
            _=>"failed",
        };
        cua_hub.mark_goal_verification_delivery(&outcome.task_id,state);
    }
    Ok(())
}

#[tauri::command]
async fn cua_intent_reject(
    window: WebviewWindow,
    state: State<'_, TaskState>,
    task_id: String,
    intent_ref: String,
) -> Result<(), String> {
    if window.label() != "cua-control" {
        return Err("不允许的窗口".into());
    }
    let host = Arc::clone(&state.0);
    tauri::async_runtime::spawn_blocking(move || {
        let now = unix_now_ms()?;
        let mut host = host.lock().map_err(|_| "任务存储不可用")?;
        host.as_mut()
            .ok_or("任务存储未就绪")?
            .reject_cua_intent(&task_id, &intent_ref, now)
            .map_err(|_| "发送拒绝失败".to_owned())
    })
    .await
    .map_err(|_| "发送拒绝中断".to_owned())?
}

#[tauri::command]
async fn task_confirm(
    window: WebviewWindow,
    state: State<'_, TaskState>,
    task_id: String,
    expected_sequence: String,
    confirmation_id: String,
    comment: Option<String>,
) -> Result<(), String> {
    if window.label() != "task-space" {
        return Err("不允许的窗口".into());
    }
    let expected = expected_sequence
        .parse::<u64>()
        .map_err(|_| "任务序号不可用")?;
    let host = Arc::clone(&state.0);
    let pet = window.app_handle().get_webview_window("pet");
    let (presentation, terminal) = tauri::async_runtime::spawn_blocking(move || {
        let mut host = host.lock().map_err(|_| "任务存储不可用")?;
        let host = host.as_mut().ok_or("任务存储未就绪，请退出后重试")?;
        let task = host
            .confirm_result(&task_id, expected, &confirmation_id, comment.as_deref())
            .map_err(|error| error.message().to_owned())?;
        Ok::<_, String>((
            host.presentation().ok(),
            matches!(
                task.status,
                yonder_application::Status::Completed | yonder_application::Status::Failed
            ),
        ))
    })
    .await
    .map_err(|_| "结果确认中断".to_owned())??;
    if !terminal {
        return Err("确认未保持任务终态".into());
    }
    if let (Some(pet), Some((has_tasks, task_state, step_label))) = (pet, presentation) {
        yonder_desktop::emit_pet_presentation(&pet, has_tasks, task_state, step_label.as_deref());
    }
    Ok(())
}

#[tauri::command]
async fn command_approval_list(
    window: WebviewWindow,
    state: State<'_, TaskState>,
    task_id: String,
) -> Result<Vec<CommandApprovalSummaryView>, String> {
    if !is_command_approval_window(window.label()) {
        return Err("不允许的窗口".into());
    }
    let host = Arc::clone(&state.0);
    tauri::async_runtime::spawn_blocking(move || {
        let now = unix_now_ms()?;
        let mut host = host.lock().map_err(|_| "任务存储不可用")?;
        host.as_mut()
            .ok_or("任务存储未就绪")?
            .list_command_approvals(&task_id, now)
            .map(|items| {
                items
                    .into_iter()
                    .map(command_approval_summary_view)
                    .collect()
            })
            .map_err(|_| "命令批准列表不可用".to_owned())
    })
    .await
    .map_err(|_| "命令批准列表读取中断".to_owned())?
}

#[tauri::command]
async fn command_approval_preview(
    window: WebviewWindow,
    state: State<'_, TaskState>,
    task_id: String,
    command_id: String,
) -> Result<CommandApprovalPreviewView, String> {
    if !is_command_approval_window(window.label()) {
        return Err("不允许的窗口".into());
    }
    let host = Arc::clone(&state.0);
    tauri::async_runtime::spawn_blocking(move || {
        let now = unix_now_ms()?;
        let mut host = host.lock().map_err(|_| "任务存储不可用")?;
        host.as_mut()
            .ok_or("任务存储未就绪")?
            .preview_command_approval(&task_id, &command_id, now)
            .map(command_approval_preview_view)
            .map_err(|_| "命令批准预览不可用".to_owned())
    })
    .await
    .map_err(|_| "命令预览中断".to_owned())?
}

#[tauri::command]
async fn command_approval_approve(
    window: WebviewWindow,
    state: State<'_, TaskState>,
    task_id: String,
    command_id: String,
) -> Result<CommandApprovalSummaryView, String> {
    if !is_command_approval_window(window.label()) {
        return Err("不允许的窗口".into());
    }
    let host = Arc::clone(&state.0);
    tauri::async_runtime::spawn_blocking(move || {
        let now = unix_now_ms()?;
        let mut host = host.lock().map_err(|_| "任务存储不可用")?;
        host.as_mut()
            .ok_or("任务存储未就绪")?
            .approve_command(&task_id, &command_id, now)
            .map(command_approval_summary_view)
            .map_err(|_| "命令批准失败".to_owned())
    })
    .await
    .map_err(|_| "命令批准中断".to_owned())?
}

#[tauri::command]
async fn command_approval_reject(
    window: WebviewWindow,
    state: State<'_, TaskState>,
    task_id: String,
    command_id: String,
) -> Result<(), String> {
    if !is_command_approval_window(window.label()) {
        return Err("不允许的窗口".into());
    }
    let host = Arc::clone(&state.0);
    tauri::async_runtime::spawn_blocking(move || {
        let now = unix_now_ms()?;
        let mut host = host.lock().map_err(|_| "任务存储不可用")?;
        host.as_mut()
            .ok_or("任务存储未就绪")?
            .reject_command(&task_id, &command_id, now)
            .map_err(|_| "命令拒绝失败".to_owned())
    })
    .await
    .map_err(|_| "命令拒绝中断".to_owned())?
}

#[tauri::command]
fn command_approval_close(window: WebviewWindow) -> Result<(), String> {
    if window.label() != "command-approval" {
        return Err("不允许的窗口".into());
    }
    window.hide().map_err(|_| "命令授权卡关闭失败".to_owned())
}

#[tauri::command]
async fn file_grant_choose(
    window: WebviewWindow,
    state: State<'_, TaskState>,
    task_id: String,
    purpose: String,
) -> Result<Option<FileGrantView>, String> {
    if window.label() != "task-space" {
        return Err("不允许的窗口".into());
    }
    let purpose = file_grant_purpose(&purpose)?;
    let selected = tauri::async_runtime::spawn_blocking(move || choose_file_for_grant(purpose))
        .await
        .map_err(|_| "文件选择中断".to_owned())??;
    let Some(selected) = selected else {
        return Ok(None);
    };
    let host = Arc::clone(&state.0);
    let grant = tauri::async_runtime::spawn_blocking(move || {
        let now = unix_now_ms()?;
        host.lock()
            .map_err(|_| "任务存储不可用")?
            .as_mut()
            .ok_or("任务存储未就绪，请退出后重试")?
            .issue_file_grant(&task_id, purpose, &selected, now)
            .map(file_grant_view)
            .map_err(|error| error.message().to_owned())
    })
    .await
    .map_err(|_| "文件授权中断".to_owned())??;
    Ok(Some(grant))
}

#[tauri::command]
async fn file_grant_list(
    window: WebviewWindow,
    state: State<'_, TaskState>,
    task_id: String,
) -> Result<Vec<FileGrantView>, String> {
    if window.label() != "task-space" {
        return Err("不允许的窗口".into());
    }
    let host = Arc::clone(&state.0);
    tauri::async_runtime::spawn_blocking(move || {
        let now = unix_now_ms()?;
        host.lock()
            .map_err(|_| "任务存储不可用")?
            .as_mut()
            .ok_or("任务存储未就绪，请退出后重试")?
            .list_file_grants(&task_id, now)
            .map(|grants| grants.into_iter().map(file_grant_view).collect())
            .map_err(|error| error.message().to_owned())
    })
    .await
    .map_err(|_| "文件授权查询中断".to_owned())?
}

#[tauri::command]
async fn file_grant_revoke(
    window: WebviewWindow,
    state: State<'_, TaskState>,
    task_id: String,
    grant_id: String,
) -> Result<(), String> {
    if window.label() != "task-space" {
        return Err("不允许的窗口".into());
    }
    let host = Arc::clone(&state.0);
    tauri::async_runtime::spawn_blocking(move || {
        host.lock()
            .map_err(|_| "任务存储不可用")?
            .as_mut()
            .ok_or("任务存储未就绪，请退出后重试")?
            .revoke_file_grant(&task_id, &grant_id)
            .map_err(|error| error.message().to_owned())
    })
    .await
    .map_err(|_| "文件授权撤销中断".to_owned())?
}

#[tauri::command]
async fn browser_task_space_open(
    window: WebviewWindow,
    state: State<'_, TaskState>,
    task_id: String,
    expected_sequence: String,
) -> Result<(), String> {
    if window.label() != "task-space" {
        return Err("不允许的窗口".into());
    }
    let expected = expected_sequence
        .parse::<u64>()
        .map_err(|_| "任务序号不可用")?;
    let host = Arc::clone(&state.0);
    tauri::async_runtime::spawn_blocking(move || {
        host.lock()
            .map_err(|_| "任务存储不可用")?
            .as_mut()
            .ok_or("任务存储未就绪，请退出后重试")?
            .user_browser_handoff(&task_id, expected)
            .map_err(|_| "无法打开对应的 ego-lite Task Space".to_owned())
    })
    .await
    .map_err(|_| "ego-lite 交接中断".to_owned())??;
    window.hide().map_err(|_| "任务菜单收起失败".to_owned())
}

#[tauri::command]
async fn jev_config_get(
    window: WebviewWindow,
    state: State<'_, TaskState>,
) -> Result<yonder_application::jev_config::JevConfig, String> {
    if window.label() != "jev-settings" {
        return Err("不允许的窗口".into());
    }
    let host = Arc::clone(&state.0);
    tauri::async_runtime::spawn_blocking(move || {
        host.lock()
            .map_err(|_| "任务存储不可用")?
            .as_mut()
            .ok_or("任务存储未就绪，请退出后重试")?
            .jev_config()
            .map_err(|_| "Jev 配置读取失败".to_owned())
    })
    .await
    .map_err(|_| "Jev 配置读取中断".to_owned())?
}

#[tauri::command]
async fn jev_config_save(
    window: WebviewWindow,
    state: State<'_, TaskState>,
    config: yonder_application::jev_config::JevConfig,
) -> Result<yonder_application::jev_config::JevConfig, String> {
    if window.label() != "jev-settings" {
        return Err("不允许的窗口".into());
    }
    let host = Arc::clone(&state.0);
    tauri::async_runtime::spawn_blocking(move || {
        host.lock()
            .map_err(|_| "任务存储不可用")?
            .as_mut()
            .ok_or("任务存储未就绪，请退出后重试")?
            .save_jev_config(config)
            .map_err(|_| "Jev 配置无效或保存失败".to_owned())
    })
    .await
    .map_err(|_| "Jev 配置保存中断".to_owned())?
}

#[tauri::command]
async fn jev_credential_status(window: WebviewWindow) -> Result<bool, String> {
    if window.label() != "jev-settings" {
        return Err("不允许的窗口".into());
    }
    Ok(yonder_adapters::jev::jev_credential_configured(
        "Yonder", "jev",
    ))
}

#[tauri::command]
async fn jev_credential_save(window: WebviewWindow, api_key: String) -> Result<(), String> {
    if window.label() != "jev-settings" {
        return Err("不允许的窗口".into());
    }
    yonder_adapters::jev::set_jev_credential("Yonder", "jev", &api_key)
        .map_err(|_| "API Key 未能写入 macOS Keychain".to_owned())
}

#[tauri::command]
fn jev_settings_close(window: WebviewWindow) -> Result<(), String> {
    if window.label() != "jev-settings" {
        return Err("不允许的窗口".into());
    }
    window.hide().map_err(|_| "Jev 设置窗口关闭失败".to_owned())
}

#[tauri::command]
async fn agent_registry_list(
    window: WebviewWindow,
    state: State<'_, TaskState>,
) -> Result<Vec<yonder_application::agent_registry::AgentRegistration>, String> {
    if window.label() != "agent-settings" {
        return Err("不允许的窗口".into());
    }
    let host = Arc::clone(&state.0);
    tauri::async_runtime::spawn_blocking(move || {
        host.lock()
            .map_err(|_| "任务存储不可用")?
            .as_mut()
            .ok_or("任务存储未就绪，请退出后重试")?
            .list_agents()
            .map_err(|_| "Agent列表读取失败".to_owned())
    })
    .await
    .map_err(|_| "Agent列表读取中断".to_owned())?
}

#[tauri::command]
async fn agent_registry_register(
    window: WebviewWindow,
    state: State<'_, TaskState>,
    agent_id: String,
) -> Result<yonder_application::agent_registry::AgentRegistration, String> {
    if window.label() != "agent-settings" {
        return Err("不允许的窗口".into());
    }
    let host = Arc::clone(&state.0);
    tauri::async_runtime::spawn_blocking(move || {
        let now = unix_now_ms()?;
        host.lock()
            .map_err(|_| "任务存储不可用")?
            .as_mut()
            .ok_or("任务存储未就绪，请退出后重试")?
            .register_agent(&agent_id, now)
            .map_err(|_| "Agent ID无效或登记失败".to_owned())
    })
    .await
    .map_err(|_| "Agent登记中断".to_owned())?
}

#[tauri::command]
async fn agent_registry_set_status(
    window: WebviewWindow,
    state: State<'_, TaskState>,
    hub: State<'_, yonder_desktop::agent_input::AgentInputHub>,
    agent_id: String,
    status: yonder_application::agent_registry::AgentRegistrationStatus,
) -> Result<yonder_application::agent_registry::AgentRegistration, String> {
    if window.label() != "agent-settings" {
        return Err("不允许的窗口".into());
    }
    let host = Arc::clone(&state.0);
    let result = tauri::async_runtime::spawn_blocking(move || {
        let now = unix_now_ms()?;
        host.lock()
            .map_err(|_| "任务存储不可用")?
            .as_mut()
            .ok_or("任务存储未就绪，请退出后重试")?
            .set_agent_status(&agent_id, status, now)
            .map_err(|_| "Agent状态更新失败".to_owned())
    })
    .await
    .map_err(|_| "Agent状态更新中断".to_owned())??;
    if result.status != yonder_application::agent_registry::AgentRegistrationStatus::Enabled {
        hub.disconnect_agent(&result.agent_id);
    }
    Ok(result)
}

#[tauri::command]
fn agent_settings_close(window: WebviewWindow) -> Result<(), String> {
    if window.label() != "agent-settings" {
        return Err("不允许的窗口".into());
    }
    window
        .hide()
        .map_err(|_| "Agent管理窗口关闭失败".to_owned())
}

#[tauri::command]
fn voice_reply_config_get(
    window: WebviewWindow,
    state: State<'_, yonder_desktop::voice_reply::VoiceReplyRuntime>,
) -> Result<yonder_desktop::voice_reply::VoiceReplyConfig, String> {
    if window.label() != "agent-settings" {
        return Err("不允许的窗口".into());
    }
    Ok(state.config())
}

#[tauri::command]
fn voice_reply_config_save(
    window: WebviewWindow,
    state: State<'_, yonder_desktop::voice_reply::VoiceReplyRuntime>,
    enabled: bool,
) -> Result<yonder_desktop::voice_reply::VoiceReplyConfig, String> {
    if window.label() != "agent-settings" {
        return Err("不允许的窗口".into());
    }
    state.set_enabled(enabled);
    Ok(state.config())
}

#[tauri::command]
fn voice_reply_preview(
    window: WebviewWindow,
    state: State<'_, yonder_desktop::voice_reply::VoiceReplyRuntime>,
) -> Result<(), String> {
    if window.label() != "agent-settings" {
        return Err("不允许的窗口".into());
    }
    state.preview().map_err(str::to_owned)
}

#[tauri::command]
fn voice_reply_stop(
    window: WebviewWindow,
    state: State<'_, yonder_desktop::voice_reply::VoiceReplyRuntime>,
) -> Result<(), String> {
    if window.label() != "region-preview" {
        return Err("不允许的窗口".into());
    }
    state.stop();
    Ok(())
}

fn main() {
    if std::env::args_os().nth(1).as_deref() == Some(std::ffi::OsStr::new("--release-build-info")) {
        println!(
            "{}",
            serde_json::json!({
                "schema": 1,
                "package": env!("CARGO_PKG_NAME"),
                "version": env!("CARGO_PKG_VERSION"),
                "profile": env!("YONDER_BUILD_PROFILE"),
                "commit": env!("YONDER_BUILD_COMMIT"),
            })
        );
        return;
    }
    tauri::Builder::default()
        .manage(pet_window::PetWindowState::default())
        .invoke_handler(tauri::generate_handler![task_query, user_takeover, cua_control_takeover, cua_control_presentation, cua_intent_confirmation, cua_intent_approve, cua_intent_reject, task_confirm, command_approval_list, command_approval_preview, command_approval_approve, command_approval_reject, command_approval_close, file_grant_choose, file_grant_list, file_grant_revoke, browser_task_space_open, jev_config_get, jev_config_save, jev_credential_status, jev_credential_save, jev_settings_close, agent_registry_list, agent_registry_register, agent_registry_set_status, agent_settings_close, voice_reply_config_get, voice_reply_config_save, voice_reply_preview, voice_reply_stop, task_menu_show, task_menu_hide, task_menu_close, pet_is_visible, pet_task_state, pet_agent_connected, pet_pack_assets, pet_window::pet_dock, pet_window::pet_wake, voice_input_open, voice_input_start, voice_input_stop, voice_input_close, voice_input_phase, region_voice_start, region_voice_stop, region_preview_open, region_preview_hide_for_capture, region_preview_capture, region_preview_show_review, region_preview_text_only, region_preview_submit, region_reply_dismiss, region_preview_close, region_preview_reselect])
        .setup(|app| {
            release_contract::validate()?;
            #[cfg(target_os = "macos")]
            app.set_activation_policy(tauri::ActivationPolicy::Accessory);
            let pet = app.get_webview_window("pet").ok_or("小龙窗口未创建")?;
            app.get_webview_window("task-space").ok_or("任务菜单未创建")?.hide()?;
            app.get_webview_window("voice-input").ok_or("语音卡未创建")?.hide()?;
            app.get_webview_window("region-preview").ok_or("圈选窗口未创建")?.hide()?;
            let cua_control=app.get_webview_window("cua-control").ok_or("CUA 控制卡未创建")?;
            cua_control.hide()?;
            let command_approval=app.get_webview_window("command-approval").ok_or("命令授权卡未创建")?;
            command_approval.hide()?;
            app.get_webview_window("jev-settings").ok_or("Jev 设置窗口未创建")?.hide()?;
            app.get_webview_window("agent-settings").ok_or("Agent管理窗口未创建")?.hide()?;
            #[cfg(target_os = "macos")]
            {
                use objc2_app_kit::{NSWindow, NSWindowCollectionBehavior as Behavior};
                // 小龙与任务菜单采用相同Space/全屏辅助行为。
                for window in [pet.clone(), app.get_webview_window("task-space").ok_or("任务菜单未创建")?, app.get_webview_window("voice-input").ok_or("语音卡未创建")?, app.get_webview_window("region-preview").ok_or("圈选窗口未创建")?, cua_control.clone(), command_approval.clone(), app.get_webview_window("jev-settings").ok_or("Jev 设置窗口未创建")?, app.get_webview_window("agent-settings").ok_or("Agent管理窗口未创建")?] {
                let native = unsafe { &*window.ns_window()?.cast::<NSWindow>() };
                let mut behavior = native.collectionBehavior();
                if objc2::available!(macos = 13.0) {
                    behavior = (behavior & !(Behavior::Primary | Behavior::Auxiliary)) | Behavior::CanJoinAllApplications;
                }
                native.setCollectionBehavior((behavior & !(Behavior::FullScreenPrimary | Behavior::FullScreenNone | Behavior::FullScreenAllowsTiling))
                    | Behavior::FullScreenAuxiliary | Behavior::FullScreenDisallowsTiling);
                }
            }
            pet.center()?;
            pet.show()?;
            let cua_hub = yonder_desktop::CuaControlHub::default();
            let data_directory=app.path().app_data_dir()?;
            let mut task_host=TaskHost::open(&data_directory).map_err(|error|{
                eprintln!("Yonder TaskHost 初始化失败：{error:?}");
                std::io::Error::other("Yonder TaskHost 初始化失败，拒绝启动本地Gateway")
            })?;
            #[cfg(target_os = "macos")]
            task_host.set_cua_control_hub(cua_hub.clone());
            let host=Arc::new(Mutex::new(Some(task_host)));
            app.manage(TaskState(Arc::clone(&host)));
            app.manage(PreviewState(Mutex::new(yonder_application::region_preview::Session::default())));
            #[cfg(any(target_os = "macos", target_os = "windows"))]
            let _ = REGION_PREVIEW_APP.set(app.handle().clone());
            let input_hub = yonder_desktop::agent_input::AgentInputHub::default();
            let voice_reply = yonder_desktop::voice_reply::VoiceReplyRuntime::new(app.handle().clone());
            app.manage(voice_input::VoiceRuntime::new(app.handle().clone(), input_hub.clone()));
            app.manage(voice_reply.clone());
            app.manage(input_hub.clone());
            app.manage(cua_hub.clone());
            #[cfg(target_os = "macos")]
            app.manage(yonder_desktop::local_agent_socket::Server::start(
                host.clone(), app.path().app_data_dir()?.join("agent.sock"), pet.clone(), input_hub, cua_control, cua_hub, voice_reply
            )?);
            if cfg!(all(debug_assertions, target_os = "macos")) && std::env::args_os().any(|arg| arg == "--local-agent-stdio") {
                // AD-AG-03：父进程私有管道，仅显式研发启动；不等待阻塞读线程退出。
                std::thread::Builder::new().name("local-agent-stdio".into()).spawn(move || {
                    if yonder_desktop::local_agent_stdio::serve(host).is_err() {
                        eprintln!("本地Agent研发连接关闭");
                    }
                })?;
            }
            let show = MenuItem::with_id(app, "tasks", "任务总览", true, None::<&str>)?;
            let region = MenuItem::with_id(app, "region", "圈选提问（预览）", true, None::<&str>)?;
            let import = MenuItem::with_id(app, "pet-pack-import", "导入桌宠资源包", true, None::<&str>)?;
            let jev = MenuItem::with_id(app, "jev", "Jev 快脑设置", true, None::<&str>)?;
            let agents = MenuItem::with_id(app, "agents", "Agent 管理", true, None::<&str>)?;
            let quit = MenuItem::with_id(app, "quit", "退出任务面板", true, None::<&str>)?;
            let menu = Menu::with_items(app, &[&show, &region, &import, &jev, &agents, &quit])?;
            let mut rgba = vec![0u8; 16 * 16 * 4];
            for y in 3..13 { for x in 3..13 {
                if y <= 4 || (7..=8).contains(&x) { rgba[(y * 16 + x) * 4 + 3] = 255; }
            }}
            TrayIconBuilder::with_id("task-space-tray")
                .icon(tauri::image::Image::new_owned(rgba, 16, 16)).icon_as_template(true)
                .tooltip("Yonda 任务总览").menu(&menu)
                .on_menu_event(|app, event| match event.id.as_ref() {
                    "tasks" => { let _ = show_menu(app); },
                    "region" => { let app=app.clone(); tauri::async_runtime::spawn(async move { let state=Arc::clone(&app.state::<TaskState>().0); let result=pause_for_region(state).await; let preview=app.state::<PreviewState>(); if let Err(error)=result.and_then(|_|show_region_preview(&app,&preview)){show_region_feedback(&app,&preview,&error);} }); },
                    "pet-pack-import" => {
                        let Some(path) = rfd::FileDialog::new().add_filter("桌宠资源包", &["zip"]).pick_file() else { return };
                        let Some(packs) = app.path().app_data_dir().ok().map(|path| path.join("pet-packs")) else { return };
                        let Some(pet) = app.get_webview_window("pet") else { return };
                        let _ = pet.eval("window.dispatchEvent(new CustomEvent('yonda-pet-pack-status',{detail:'validating'}))");
                        let detail = match pet_pack::import_pet_pack(&path, &packs) {
                            Ok(()) => "success",
                            Err(pet_pack::PetPackError::LimitExceeded) => "unsafe",
                            Err(pet_pack::PetPackError::Io) => "unavailable",
                            Err(_) => "invalid",
                        };
                        let _ = pet.eval(&format!("window.dispatchEvent(new CustomEvent('yonda-pet-pack-status',{{detail:'{detail}'}}))"));
                    },
                    "jev" => { let _ = show_jev_settings(app); },
                    "agents" => { let _ = show_agent_settings(app); },
                    "quit" => app.exit(0),
                    _ => {}
                }).build(app)?;
            Ok(())
        })
        .on_window_event(|window, event| {
            if window.label() == "task-space" || window.label() == "voice-input" || window.label() == "region-preview" || window.label() == "cua-control" || window.label() == "command-approval" || window.label() == "jev-settings" || window.label() == "agent-settings" {
                if let tauri::WindowEvent::CloseRequested { api, .. } = event {
                    api.prevent_close();
                    if window.label() == "voice-input" { window.app_handle().state::<voice_input::VoiceRuntime>().cancel(voice_input::VoiceTarget::Direct); }
                    if window.label() == "region-preview" { let _ = clear_region_preview(window.app_handle(), Some("close"), None); }
                    let _ = window.hide();
                }
            }
        })
        .run(tauri::generate_context!())
        .expect("Yonda任务面板启动失败");
}
