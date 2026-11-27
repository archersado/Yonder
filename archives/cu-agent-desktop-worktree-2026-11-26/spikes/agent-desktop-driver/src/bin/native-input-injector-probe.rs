//! CU-S6 other-process injection fixture: one F24 key-up event, no key-down or text.

#[cfg(target_os = "windows")]
fn main() -> anyhow::Result<()> {
    use anyhow::ensure;
    use windows_sys::Win32::UI::Input::KeyboardAndMouse::{
        INPUT, INPUT_0, INPUT_KEYBOARD, KEYBDINPUT, KEYEVENTF_KEYUP, SendInput, VK_F24,
    };

    let mut args = std::env::args().skip(1);
    let delay_ms = match args.next().as_deref() {
        None => 0,
        Some("--delay-ms") => args
            .next()
            .ok_or_else(|| anyhow::anyhow!("delay required"))?
            .parse::<u64>()?,
        Some(_) => anyhow::bail!("usage: [--delay-ms 1..1000]"),
    };
    ensure!(
        delay_ms <= 1000 && args.next().is_none(),
        "usage: [--delay-ms 1..1000]"
    );
    if delay_ms > 0 {
        std::thread::sleep(std::time::Duration::from_millis(delay_ms));
    }
    let input = INPUT {
        r#type: INPUT_KEYBOARD,
        Anonymous: INPUT_0 {
            ki: KEYBDINPUT {
                wVk: VK_F24,
                wScan: 0,
                dwFlags: KEYEVENTF_KEYUP,
                time: 0,
                dwExtraInfo: 0,
            },
        },
    };
    let sent = unsafe { SendInput(1, &input, std::mem::size_of::<INPUT>() as i32) };
    println!(
        "{}",
        serde_json::json!({
            "schema_version": "yonder-input-injector-probe/v1",
            "platform": "windows",
            "event_kind": "f24_key_up_only",
            "sent": sent == 1,
            "admission_ready": false,
        })
    );
    ensure!(sent == 1, "diagnostic injection not delivered");
    Ok(())
}

#[cfg(not(target_os = "windows"))]
fn main() -> anyhow::Result<()> {
    anyhow::bail!("native input injection fixture requires Windows")
}
