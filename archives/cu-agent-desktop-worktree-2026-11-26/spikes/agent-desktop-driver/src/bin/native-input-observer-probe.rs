//! Read-only Windows hook readiness and aggregate input generation probe.

#[cfg(target_os = "windows")]
fn main() -> anyhow::Result<()> {
    use anyhow::{Context, ensure};
    use std::{process::Command, thread, time::Duration};
    use yonder_agent_desktop_driver_spike::host_oracle::windows_input::InputHookDiagnostic;

    let mut args = std::env::args().skip(1);
    let duration_ms: u64 = args.next().context("duration_ms required")?.parse()?;
    let mode = args.next();
    ensure!(
        (100..=30_000).contains(&duration_ms)
            && mode
                .as_deref()
                .is_none_or(|value| value == "--stop-observer" || value == "--detach-observer")
            && args.next().is_none(),
        "usage: duration_ms [--stop-observer|--detach-observer]"
    );
    let fault = mode.as_deref() == Some("--stop-observer");
    let detach = mode.as_deref() == Some("--detach-observer");
    let mut observer = InputHookDiagnostic::start()?;
    let before = observer.sample();
    ensure!(
        before.diagnostic_thread_running && !before.thread_or_desktop_lost,
        "input diagnostic thread unavailable"
    );
    thread::sleep(Duration::from_millis(duration_ms));
    let live = observer.sample();
    let thread_exit_marked_lost = if fault {
        observer.stop_thread_for_diagnostic()?
    } else {
        false
    };
    let hooks_detached = if detach {
        observer.detach_hooks_for_diagnostic()?
    } else {
        false
    };
    let before_detached_injection = observer.sample();
    let detached_injection_sent = if detach {
        let mut injector = std::env::current_exe()?;
        injector.set_file_name("native-input-injector-probe.exe");
        let output = Command::new(injector).output()?;
        let result: serde_json::Value = serde_json::from_slice(&output.stdout)?;
        output.status.success() && result["sent"] == true
    } else {
        false
    };
    if detach {
        thread::sleep(Duration::from_millis(100));
    }
    let after = observer.sample();
    println!(
        "{}",
        serde_json::json!({
            "schema_version": "yonder-agent-desktop-input-observer-probe/v1",
            "platform": "windows",
            "diagnostic_thread_running_before": before.diagnostic_thread_running,
            "diagnostic_thread_running_after": after.diagnostic_thread_running,
            "thread_or_desktop_lost": after.thread_or_desktop_lost,
            "fault_injected": fault,
            "live_thread_before_fault": live.diagnostic_thread_running,
            "fault_detected": fault && after.thread_or_desktop_lost && !after.diagnostic_thread_running,
            "thread_exit_marked_lost": thread_exit_marked_lost,
            "hooks_detached_for_diagnostic": hooks_detached,
            "detached_injection_sent": detached_injection_sent,
            "detached_injection_observed": after.unknown_count > before_detached_injection.unknown_count,
            "admission_ready": after.admission_ready,
            "hook_health_proven": false,
            "generation_non_decreasing": after.generation >= before.generation,
            "user_events_observed": after.user_count.saturating_sub(before.user_count),
            "unknown_injected_events_observed": after.unknown_count.saturating_sub(before.unknown_count),
            "driver_attribution_proven": false,
            "human_input_sample_proven": false,
        })
    );
    ensure!(
        if fault {
            thread_exit_marked_lost
                && after.thread_or_desktop_lost
                && !after.diagnostic_thread_running
        } else if detach {
            hooks_detached
                && detached_injection_sent
                && !after.thread_or_desktop_lost
                && after.diagnostic_thread_running
                && after.unknown_count == before_detached_injection.unknown_count
        } else {
            after.diagnostic_thread_running && !after.thread_or_desktop_lost
        },
        "unexpected input diagnostic thread state"
    );
    Ok(())
}

#[cfg(not(target_os = "windows"))]
fn main() -> anyhow::Result<()> {
    anyhow::bail!("native input observer probe requires Windows")
}
