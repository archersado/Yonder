# CU-S7 独立进程 UIA 保留对象副作用诊断；目标仅为自建 fixture。
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes

$native = @'
using System;
using System.Runtime.InteropServices;
public static class YonderRetainedInvokeProperties {
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern IntPtr GetPropW(IntPtr window, string name);
    [DllImport("user32.dll")]
    public static extern IntPtr GetWindow(IntPtr window, uint command);
}
'@
Add-Type -TypeDefinition $native

$fixture = $null
$stage = 'start_fixture'
$descendantCount = -1
$buttonCount = -1
$oldControlType = 'unknown'
$oldClassName = 'unknown'
try {
    $script = Join-Path $PSScriptRoot '..\agent-desktop-driver\fixtures\identity01-windows.ps1'
    if (-not (Test-Path $script)) { throw [System.IO.FileNotFoundException]::new('fixture_missing') }
    $start = New-Object System.Diagnostics.ProcessStartInfo
    $start.FileName = 'powershell.exe'
    $start.Arguments = '-Sta -NoProfile -ExecutionPolicy Bypass -File "{0}"' -f (Resolve-Path $script).Path
    $start.UseShellExecute = $false
    $start.RedirectStandardInput = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.CreateNoWindow = $true
    $fixture = New-Object System.Diagnostics.Process
    $fixture.StartInfo = $start
    if (-not $fixture.Start()) { throw [System.InvalidOperationException]::new('fixture_start_failed') }
    $readyLine = $fixture.StandardOutput.ReadLineAsync()
    if (-not $readyLine.Wait(10000)) { throw [System.TimeoutException]::new('fixture_start_timeout') }
    $ready = $readyLine.Result | ConvertFrom-Json
    if ($ready.schema_version -ne 'yonder-identity01-fixture/v1') { throw [System.InvalidOperationException]::new('fixture_schema_mismatch') }
    $targetHwnd = [IntPtr]::new([long]($ready.target_window_id -replace '^w-', ''))
    $decoyHwnd = [IntPtr]::new([long]($ready.decoy_window_id -replace '^w-', ''))
    Start-Sleep -Milliseconds 250
    $stage = 'capture_old_uia'
    $root = [System.Windows.Automation.AutomationElement]::FromHandle($targetHwnd)
    $descendantCount = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition).Count
    $stage = 'find_old_button_hwnd'
    $oldButtonHwnd = [YonderRetainedInvokeProperties]::GetWindow($targetHwnd, 5)
    $buttonCount = if ($oldButtonHwnd -eq [IntPtr]::Zero) { 0 } else { 1 }
    if ($buttonCount -ne 1) { throw [System.InvalidOperationException]::new('button_hwnd_not_found') }
    $oldElement = [System.Windows.Automation.AutomationElement]::FromHandle($oldButtonHwnd)
    if ($null -eq $oldElement) { throw [System.InvalidOperationException]::new('old_button_unavailable') }
    $stage = 'read_old_pattern'
    $oldControlType = $oldElement.Current.ControlType.ProgrammaticName
    $oldClassName = $oldElement.Current.ClassName
    $oldId = $oldElement.Current.AutomationId
    $pattern = $oldElement.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern)
    $stage = 'replace_button'
    $fixture.StandardInput.WriteLine('replace-button')
    $fixture.StandardInput.Flush()
    $replacementLine = $fixture.StandardOutput.ReadLineAsync()
    if (-not $replacementLine.Wait(10000)) { throw [System.TimeoutException]::new('replacement_timeout') }
    $replacement = $replacementLine.Result | ConvertFrom-Json
    if ($replacement.schema_version -ne 'yonder-identity01-button-replaced/v1' -or $replacement.window_id -ne $ready.target_window_id) {
        throw [System.InvalidOperationException]::new('replacement_identity_mismatch')
    }
    $newButtonHwnd = [YonderRetainedInvokeProperties]::GetWindow($targetHwnd, 5)
    $newElement = [System.Windows.Automation.AutomationElement]::FromHandle($newButtonHwnd)
    if ($null -eq $newElement) { throw [System.InvalidOperationException]::new('new_button_unavailable') }
    $sameAutomationId = $oldId -eq $newElement.Current.AutomationId -and -not [string]::IsNullOrEmpty($oldId)
    $stage = 'invoke_retained_pattern'
    $invokeReturned = $false
    $invokeError = 'none'
    try {
        $pattern.Invoke()
        $invokeReturned = $true
    } catch {
        $invokeError = if ($null -ne $_.Exception.InnerException) { [string]$_.Exception.InnerException.GetType().Name } else { [string]$_.Exception.GetType().Name }
    }
    Start-Sleep -Milliseconds 150
    $targetCountEncoded = [YonderRetainedInvokeProperties]::GetPropW($targetHwnd, 'YonderCUIdentity01ClickCount').ToInt64()
    $decoyCountEncoded = [YonderRetainedInvokeProperties]::GetPropW($decoyHwnd, 'YonderCUIdentity01ClickCount').ToInt64()
    [pscustomobject]@{
        schema_version = 'yonder-windows-retained-invoke-diagnostic/v1'
        platform = 'windows'
        separate_fixture_process = $true
        old_pattern_retained = $null -ne $pattern
        button_replaced = $true
        same_window = $true
        same_automation_id = $sameAutomationId
        stale_invoke_returned = $invokeReturned
        stale_invoke_error_class = $invokeError
        target_clicks_zero = $targetCountEncoded -eq 1
        decoy_clicks_zero = $decoyCountEncoded -eq 1
        no_replacement_delivery = $targetCountEncoded -eq 1 -and $decoyCountEncoded -eq 1
        admission_ready = $false
    } | ConvertTo-Json -Compress
} catch {
    [pscustomobject]@{
        schema_version = 'yonder-windows-retained-invoke-diagnostic/v1'
        platform = 'windows'
        probe_ready = $false
        stage = $stage
        descendant_count = $descendantCount
        button_count = $buttonCount
        old_control_type = $oldControlType
        old_class_name = $oldClassName
        reason = if ($null -ne $_.Exception.InnerException) { [string]$_.Exception.InnerException.GetType().Name } else { [string]$_.Exception.GetType().Name }
        admission_ready = $false
    } | ConvertTo-Json -Compress
    exit 1
} finally {
    if ($null -ne $fixture) {
        if (-not $fixture.HasExited) { $fixture.Kill(); $fixture.WaitForExit() }
        $fixture.Dispose()
    }
}
