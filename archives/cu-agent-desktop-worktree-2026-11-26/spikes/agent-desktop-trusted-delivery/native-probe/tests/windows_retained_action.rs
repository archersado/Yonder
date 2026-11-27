#![cfg(target_os = "windows")]

use std::{
    error::Error,
    ffi::c_void,
    io::{BufRead, BufReader, Write},
    process::{Child, Command, Stdio},
};

use agent_desktop_core::{
    AccessibilityNode, Action, ActionOps, ActionRequest, CommandContext, Deadline,
    IdentifierKind, InteractionLease, PrivateFileOps, RefStore, TreeOptions,
    refs::resolve_saved_ref::resolve_saved_ref, snapshot,
};
use tempfile::TempDir;
use windows_sys::Win32::UI::WindowsAndMessaging::GetPropW;

struct Fixture(Child);

impl Drop for Fixture {
    fn drop(&mut self) {
        let _ = self.0.kill();
        let _ = self.0.wait();
    }
}

fn button_refs(node: &AccessibilityNode, out: &mut Vec<String>) {
    if node.identity.native_id.as_ref().is_some_and(|id| {
        id.kind == IdentifierKind::AutomationId && id.value == "YonderIdentity01Button"
    }) && let Some(reference) = &node.ref_id
    {
        out.push(reference.clone());
    }
    for child in &node.children {
        button_refs(child, out);
    }
}

fn click_count(window_id: &str) -> Result<isize, Box<dyn Error>> {
    let handle: isize = window_id.strip_prefix("w-").ok_or("window prefix")?.parse()?;
    let property: Vec<u16> = "YonderCUIdentity01ClickCount"
        .encode_utf16()
        .chain(std::iter::once(0))
        .collect();
    let value = unsafe { GetPropW(handle as *mut c_void, property.as_ptr()) };
    Ok(value as isize)
}

fn lease() -> Result<InteractionLease, Box<dyn Error>> {
    Ok(InteractionLease::guarded(Deadline::after(5_000)?, ())?)
}

#[test]
fn retained_handle_does_not_invoke_same_id_replacement() -> Result<(), Box<dyn Error>> {
    let home = TempDir::new()?;
    let native_home = home.path().join("native-home");
    agent_desktop_windows::WindowsPrivateFile::new().ensure_private(&native_home)?;
    unsafe {
        std::env::set_var("AGENT_DESKTOP_HOME", &native_home);
        std::env::set_var("AGENT_DESKTOP_TRACE", "off");
        std::env::set_var("AGENT_DESKTOP_SCREENSHOTS", "off");
    }
    agent_desktop_windows::ensure_owned_process_mta_and_dpi()?;
    agent_desktop_core::install_private_file_ops(Box::new(
        agent_desktop_windows::WindowsPrivateFile::new(),
    ))
    .map_err(|_| "private file ops already installed")?;

    let fixture_path = std::path::Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../fixtures/retained-windows.ps1");
    let mut fixture = Fixture(
        Command::new("powershell.exe")
            .args(["-Sta", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File"])
            .arg(fixture_path)
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .stderr(Stdio::null())
            .spawn()?,
    );
    let mut output = BufReader::new(fixture.0.stdout.take().ok_or("fixture stdout")?);
    let mut line = String::new();
    output.read_line(&mut line)?;
    let ready: serde_json::Value = serde_json::from_str(&line)?;
    assert_eq!(ready["schema_version"], "yonder-identity01-fixture/v1");
    let target = ready["target_window_id"].as_str().ok_or("target")?;
    let decoy = ready["decoy_window_id"].as_str().ok_or("decoy")?;
    assert_eq!((click_count(target)?, click_count(decoy)?), (1, 1));

    let adapter = agent_desktop_windows::WindowsAdapter::new();
    let captured = snapshot::run_with_context(
        &adapter,
        &TreeOptions::default(),
        &snapshot::SnapshotTarget {
            app_name: None,
            window_id: Some(target),
        },
        &CommandContext::default(),
        15_000,
    )?;
    assert!(captured.complete && captured.identity_unproven.is_none());
    let mut refs = Vec::new();
    button_refs(&captured.tree, &mut refs);
    assert_eq!(refs.len(), 1);
    let old_ref = RefStore::new()?.load_ref(&refs[0])?;
    let retained = resolve_saved_ref(&adapter, &old_ref, Deadline::after(10_000)?, None)?;

    let baseline = adapter.execute_action(&retained, ActionRequest::headless(Action::Click), &lease()?);
    let baseline_ok = baseline.is_ok();
    let baseline_count = click_count(target)?;
    eprintln!("retained_action_baseline_ok={baseline_ok} baseline_count={baseline_count}");
    if !baseline_ok || baseline_count != 2 {
        return Err("fixture baseline Click not available; stale action cannot be judged".into());
    }

    fixture.0.stdin.as_mut().ok_or("fixture stdin")?.write_all(b"replace-button\n")?;
    line.clear();
    output.read_line(&mut line)?;
    let replaced: serde_json::Value = serde_json::from_str(&line)?;
    assert_eq!(replaced["schema_version"], "yonder-identity01-button-replaced/v1");
    assert_eq!(replaced["window_id"].as_str(), Some(target));
    assert_eq!((click_count(target)?, click_count(decoy)?), (1, 1));

    let rebound = resolve_saved_ref(&adapter, &old_ref, Deadline::after(10_000)?, None).is_ok();
    let stale = adapter.execute_action(&retained, ActionRequest::headless(Action::Click), &lease()?);
    let stale_result = match stale {
        Ok(result) => format!("ok_steps_{}", result.steps.len()),
        Err(error) => format!("error_{:?}", error.code),
    };
    let target_count = click_count(target)?;
    let decoy_count = click_count(decoy)?;
    eprintln!(
        "retained_action_result={stale_result} old_ref_rebound={rebound} target_count={target_count} decoy_count={decoy_count}"
    );
    assert_eq!((target_count, decoy_count), (1, 1), "stale handle changed fixture");
    Ok(())
}
