# CU-S6 受控窗口生命周期只读对照；不派发桌面输入，不输出 PID/HWND/窗口内容。
$ErrorActionPreference = 'Stop'

function Read-JsonLine($process, [int]$timeoutMs) {
    $pending = $process.StandardOutput.ReadLineAsync()
    if (-not $pending.Wait($timeoutMs)) { throw 'fixture_timeout' }
    if ([string]::IsNullOrWhiteSpace($pending.Result)) { throw 'fixture_closed' }
    return $pending.Result | ConvertFrom-Json
}

function Read-SdkTarget([int]$processId, [long]$windowId, [bool]$observeMissing = $false) {
    $start = New-Object System.Diagnostics.ProcessStartInfo
    $start.FileName = $script:node
    $start.Arguments = ('"{0}" "{1}"' -f $script:sdkProbe, $script:sdk)
    $start.UseShellExecute = $false
    $start.RedirectStandardInput = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.CreateNoWindow = $true
    $child = New-Object System.Diagnostics.Process
    $child.StartInfo = $start
    try {
        if (-not $child.Start()) { throw 'sdk_start_failed' }
        $child.StandardInput.WriteLine((@{ pid = $processId; window_id = $windowId; observe_missing = $observeMissing } | ConvertTo-Json -Compress))
        $child.StandardInput.Close()
        if (-not $child.WaitForExit(20000)) {
            $child.Kill()
            $child.WaitForExit()
            throw 'sdk_timeout'
        }
        $reply = $child.StandardOutput.ReadToEnd() | ConvertFrom-Json
        if ($child.ExitCode -ne 0 -or $reply.schema_version -ne 'yonder-windows-cua-sdk-target-read/v1') {
            throw 'sdk_read_failed'
        }
        return $reply
    } finally { $child.Dispose() }
}

$node = Join-Path $env:LOCALAPPDATA 'Yonder\Toolchains\node-v24.22.1-win-x64\node.exe'
$sdk = (Resolve-Path (Join-Path $PSScriptRoot '..\..\apps\desktop\cua\node_modules\@trycua\cua-driver\dist\index.js')).Path
$sdkProbe = Join-Path $PSScriptRoot 'sdk-target-read.mjs'
$fixture = (Resolve-Path (Join-Path $PSScriptRoot '..\agent-desktop-driver\fixtures\identity01-windows.ps1')).Path
if (-not (Test-Path $node)) { throw 'node_unavailable' }

$start = New-Object System.Diagnostics.ProcessStartInfo
$start.FileName = (Get-Command powershell.exe).Source
$start.Arguments = ('-NoProfile -ExecutionPolicy Bypass -File "{0}"' -f $fixture)
$start.UseShellExecute = $false
$start.RedirectStandardInput = $true
$start.RedirectStandardOutput = $true
$start.RedirectStandardError = $true
$start.CreateNoWindow = $true
$hostProcess = New-Object System.Diagnostics.Process
$hostProcess.StartInfo = $start
try {
    if (-not $hostProcess.Start()) { throw 'fixture_start_failed' }
    $initial = Read-JsonLine $hostProcess 10000
    if ($initial.schema_version -ne 'yonder-identity01-fixture/v1' -or
        $initial.target_window_id -notmatch '^w-[0-9]+$' -or
        $initial.decoy_window_id -notmatch '^w-[0-9]+$') { throw 'fixture_invalid' }
    $processId = [int]$initial.pid
    $oldId = [long]$initial.target_window_id.Substring(2)
    $decoyId = [long]$initial.decoy_window_id.Substring(2)
    $initialTarget = Read-SdkTarget $processId $oldId
    $initialDecoy = Read-SdkTarget $processId $decoyId

    $hostProcess.StandardInput.WriteLine('replace')
    $replaced = Read-JsonLine $hostProcess 10000
    if ($replaced.schema_version -ne 'yonder-identity01-replaced/v1' -or
        [int]$replaced.pid -ne $processId -or
        $replaced.replacement_window_id -notmatch '^w-[0-9]+$') { throw 'replacement_invalid' }
    $newId = [long]$replaced.replacement_window_id.Substring(2)
    $oldAfter = Read-SdkTarget $processId $oldId $true
    $newAfter = Read-SdkTarget $processId $newId
    $decoyAfter = Read-SdkTarget $processId $decoyId
    [pscustomobject]@{
        schema_version = 'yonder-windows-cua-lifecycle-read-probe/v1'
        platform = 'windows'
        fixture_ready = $true
        initial_target_matched = [bool]$initialTarget.listed_matching_window
        initial_decoy_matched = [bool]$initialDecoy.listed_matching_window
        replacement_same_hwnd = $oldId -eq $newId
        old_target_absent_from_sdk_list = -not [bool]$oldAfter.listed_matching_window
        stale_get_window_state = [string]$oldAfter.missing_observe_status
        replacement_matched = [bool]$newAfter.listed_matching_window
        decoy_unchanged = [bool]$decoyAfter.listed_matching_window
        window_generation_proven = $false
        admission_ready = $false
    } | ConvertTo-Json -Compress
} catch {
    [pscustomobject]@{
        schema_version = 'yonder-windows-cua-lifecycle-read-probe/v1'
        platform = 'windows'
        fixture_ready = $false
        reason = [string]$_.Exception.Message
        admission_ready = $false
    } | ConvertTo-Json -Compress
    exit 1
} finally {
    if (-not $hostProcess.HasExited) { $hostProcess.Kill(); $hostProcess.WaitForExit() }
    $hostProcess.Dispose()
}
