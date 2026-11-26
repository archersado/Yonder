param(
    [Parameter(Mandatory = $true)][string]$Exe,
    [Parameter(Mandatory = $true)][string]$Model,
    [Parameter(Mandatory = $true)][string]$Wav0,
    [Parameter(Mandatory = $true)][string]$Wav1
)

$ErrorActionPreference = 'Stop'
foreach ($path in @($Exe, $Model, $Wav0, $Wav1)) {
    if (-not (Test-Path -LiteralPath $path)) { throw "Input missing: $path" }
    if ($path.Contains('"')) { throw 'Quote in path is unsupported' }
}

$startInfo = New-Object System.Diagnostics.ProcessStartInfo
$startInfo.FileName = (Resolve-Path -LiteralPath $Exe).Path
$startInfo.Arguments = ('"{0}" "{1}" "{2}"' -f $Model, $Wav0, $Wav1)
$startInfo.UseShellExecute = $false
$startInfo.CreateNoWindow = $true
$startInfo.RedirectStandardOutput = $true
$startInfo.RedirectStandardError = $true
$process = New-Object System.Diagnostics.Process
$process.StartInfo = $startInfo
$timer = [System.Diagnostics.Stopwatch]::StartNew()
try {
    if (-not $process.Start()) { throw 'Probe failed to start' }
    $peakWorkingSet = [int64]0
    while (-not $process.WaitForExit(10)) {
        $process.Refresh()
        $workingSet = [int64]$process.WorkingSet64
        if ($workingSet -gt $peakWorkingSet) { $peakWorkingSet = $workingSet }
        if ($timer.ElapsedMilliseconds -gt 30000) {
            $process.Kill()
            throw 'Probe timed out after 30 seconds'
        }
    }
    $timer.Stop()
    $process.Refresh()
    $stdout = $process.StandardOutput.ReadToEnd()
    $stderr = $process.StandardError.ReadToEnd()
    $result = $stdout | ConvertFrom-Json
    if ($process.ExitCode -ne 0 -or $result.public_audio_only -ne $true -or
        $result.matches_sequential_baseline -ne $true -or $result.both_nonempty -ne $true) {
        throw ('Public audio baseline failed; exit code {0}; stderr bytes {1}' -f
            $process.ExitCode, [Text.Encoding]::UTF8.GetByteCount($stderr))
    }
    [ordered]@{
        schema_version = 'yonder-windows-public-asr-resource/v1'
        platform = 'windows'
        public_audio_only = $true
        asr_baseline_matched = $true
        process_exit_code = $process.ExitCode
        sampled_peak_working_set_bytes = $peakWorkingSet
        process_cpu_ms = [math]::Round($process.TotalProcessorTime.TotalMilliseconds, 3)
        wall_ms = [math]::Round($timer.Elapsed.TotalMilliseconds, 3)
        standard_error_bytes = [Text.Encoding]::UTF8.GetByteCount($stderr)
        production_capacity_proven = $false
        admission_ready = $false
    } | ConvertTo-Json -Compress
} finally {
    $process.Dispose()
}
