# CU-S6 受控注入样本：独立进程仅发送一次 F24 抬键；不发送文字或鼠标动作。
$ErrorActionPreference = 'Stop'

function Start-ProbeProcess([string]$fileName, [string]$arguments) {
    $start = New-Object System.Diagnostics.ProcessStartInfo
    $start.FileName = $fileName
    $start.Arguments = $arguments
    $start.UseShellExecute = $false
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.CreateNoWindow = $true
    $child = New-Object System.Diagnostics.Process
    $child.StartInfo = $start
    if (-not $child.Start()) { throw 'probe_start_failed' }
    return $child
}

$binaryDir = (Resolve-Path (Join-Path $PSScriptRoot '..\agent-desktop-driver\target\debug')).Path
$observerPath = Join-Path $binaryDir 'native-input-observer-probe.exe'
$injectorPath = Join-Path $binaryDir 'native-input-injector-probe.exe'
$observer = $null
$injector = $null
try {
    if (-not (Test-Path $observerPath) -or -not (Test-Path $injectorPath)) {
        throw 'probe_binaries_unavailable'
    }
    $observer = Start-ProbeProcess $observerPath '2000'
    Start-Sleep -Milliseconds 350
    $injector = Start-ProbeProcess $injectorPath ''
    if (-not $injector.WaitForExit(10000)) { throw 'injector_timeout' }
    $injection = $injector.StandardOutput.ReadToEnd() | ConvertFrom-Json
    if ($injector.ExitCode -ne 0 -or $injection.schema_version -ne 'yonder-input-injector-probe/v1') {
        throw 'injector_failed'
    }
    if (-not $observer.WaitForExit(10000)) { throw 'observer_timeout' }
    $sample = $observer.StandardOutput.ReadToEnd() | ConvertFrom-Json
    if ($observer.ExitCode -ne 0 -or $sample.schema_version -ne 'yonder-agent-desktop-input-observer-probe/v1') {
        throw 'observer_failed'
    }
    [pscustomobject]@{
        schema_version = 'yonder-windows-other-process-input-probe/v1'
        platform = 'windows'
        event_kind = 'f24_key_up_only'
        injector_separate_process = $injector.Id -ne $observer.Id
        injection_sent = [bool]$injection.sent
        diagnostic_thread_running = [bool]$sample.diagnostic_thread_running_after
        unknown_injected_events_observed = [int]$sample.unknown_injected_events_observed
        user_events_observed = [int]$sample.user_events_observed
        injected_flag_observed = [bool]($sample.unknown_injected_events_observed -gt 0)
        driver_attribution_proven = $false
        hook_health_proven = $false
        admission_ready = $false
    } | ConvertTo-Json -Compress
} catch {
    [pscustomobject]@{
        schema_version = 'yonder-windows-other-process-input-probe/v1'
        platform = 'windows'
        probe_ready = $false
        reason = [string]$_.Exception.Message
        admission_ready = $false
    } | ConvertTo-Json -Compress
    exit 1
} finally {
    foreach ($child in @($injector, $observer)) {
        if ($null -ne $child) {
            if (-not $child.HasExited) { $child.Kill(); $child.WaitForExit() }
            $child.Dispose()
        }
    }
}
