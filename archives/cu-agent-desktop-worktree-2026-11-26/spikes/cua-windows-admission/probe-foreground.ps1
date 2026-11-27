param(
    [switch]$VerifySdk,
    [ValidateSet('none', 'unavailable', 'higher')][string]$IntegrityFault = 'none',
    [ValidateRange(0, 30)][int]$StartDelaySeconds = 0,
    [ValidateRange(0, 60)][int]$WaitForYonderForegroundSeconds = 0
)
# 只读 Windows 前台目标诊断。绝不派发输入，也不输出窗口标题、PID 或路径。
$ErrorActionPreference = 'Stop'

$native = @'
using System;
using System.Runtime.InteropServices;
using System.Text;

public static class YonderForegroundProbe {
    [StructLayout(LayoutKind.Sequential)]
    public struct Rect { public int Left, Top, Right, Bottom; }

    [StructLayout(LayoutKind.Sequential)]
    private struct SidAndAttributes { public IntPtr Sid; public uint Attributes; }

    [StructLayout(LayoutKind.Sequential)]
    private struct TokenMandatoryLabel { public SidAndAttributes Label; }

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern IntPtr OpenProcess(uint access, [MarshalAs(UnmanagedType.Bool)] bool inherit, uint processId);

    [DllImport("kernel32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool CloseHandle(IntPtr handle);

    [DllImport("advapi32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool OpenProcessToken(IntPtr process, uint access, out IntPtr token);

    [DllImport("advapi32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool GetTokenInformation(IntPtr token, int informationClass, IntPtr information, uint size, out uint needed);

    [DllImport("advapi32.dll")]
    private static extern IntPtr GetSidSubAuthorityCount(IntPtr sid);

    [DllImport("advapi32.dll")]
    private static extern IntPtr GetSidSubAuthority(IntPtr sid, uint index);

    [DllImport("user32.dll")]
    public static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll")]
    public static extern uint GetWindowThreadProcessId(IntPtr window, out uint processId);

    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool IsWindowVisible(IntPtr window);

    [DllImport("user32.dll")]
    public static extern IntPtr GetAncestor(IntPtr window, uint flags);

    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool GetWindowRect(IntPtr window, out Rect rect);

    [DllImport("user32.dll", SetLastError = true)]
    public static extern IntPtr OpenInputDesktop(uint flags, [MarshalAs(UnmanagedType.Bool)] bool inherit, uint access);

    [DllImport("user32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool CloseDesktop(IntPtr desktop);

    [DllImport("user32.dll")]
    public static extern IntPtr GetThreadDesktop(uint threadId);

    [DllImport("kernel32.dll")]
    public static extern uint GetCurrentThreadId();

    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool GetUserObjectInformationW(IntPtr handle, int index, StringBuilder value, uint size, out uint needed);

    private static string DesktopName(IntPtr handle) {
        var name = new StringBuilder(256);
        uint needed;
        return GetUserObjectInformationW(handle, 2, name, 512, out needed) ? name.ToString() : null;
    }

    public static bool CurrentThreadOnInputDesktop() {
        var input = OpenInputDesktop(0, false, 0x0001);
        if (input == IntPtr.Zero) return false;
        try {
            var current = GetThreadDesktop(GetCurrentThreadId());
            if (current == IntPtr.Zero) return false;
            var inputName = DesktopName(input);
            var currentName = DesktopName(current);
            return !String.IsNullOrEmpty(inputName) && inputName == currentName;
        } finally {
            CloseDesktop(input);
        }
    }

    private static int IntegrityRid(uint processId) {
        var process = OpenProcess(0x1000, false, processId);
        if (process == IntPtr.Zero) return -1;
        try {
            IntPtr token;
            if (!OpenProcessToken(process, 0x0008, out token)) return -1;
            try {
                uint needed;
                GetTokenInformation(token, 25, IntPtr.Zero, 0, out needed);
                if (needed < Marshal.SizeOf(typeof(TokenMandatoryLabel)) || needed > 1024) return -1;
                var buffer = Marshal.AllocHGlobal((int)needed);
                try {
                    if (!GetTokenInformation(token, 25, buffer, needed, out needed)) return -1;
                    var label = (TokenMandatoryLabel)Marshal.PtrToStructure(buffer, typeof(TokenMandatoryLabel));
                    if (label.Label.Sid == IntPtr.Zero) return -1;
                    var countPtr = GetSidSubAuthorityCount(label.Label.Sid);
                    if (countPtr == IntPtr.Zero) return -1;
                    byte count = Marshal.ReadByte(countPtr);
                    if (count == 0) return -1;
                    var ridPtr = GetSidSubAuthority(label.Label.Sid, (uint)(count - 1));
                    return ridPtr == IntPtr.Zero ? -1 : Marshal.ReadInt32(ridPtr);
                } finally { Marshal.FreeHGlobal(buffer); }
            } finally { CloseHandle(token); }
        } finally { CloseHandle(process); }
    }

    public static string IntegrityBand(uint processId) {
        var rid = IntegrityRid(processId);
        if (rid < 0) return "unreadable";
        if (rid < 0x1000) return "untrusted";
        if (rid < 0x2000) return "low";
        if (rid < 0x3000) return "medium";
        if (rid < 0x4000) return "high";
        if (rid < 0x5000) return "system";
        return "protected_or_custom";
    }

    // 2=unreadable, 1=higher, 0=same, -1=lower. Never expose SID or RID.
    public static int CompareIntegrity(uint targetPid, uint ownPid) {
        var own = IntegrityRid(ownPid);
        var target = IntegrityRid(targetPid);
        if (own < 0 || target < 0) return 2;
        return target > own ? 1 : target < own ? -1 : 0;
    }
}
'@

try {
    Add-Type -TypeDefinition $native -ErrorAction Stop
    if ($StartDelaySeconds -gt 0 -and $WaitForYonderForegroundSeconds -gt 0) { throw 'incompatible_wait_modes' }
    $yonderSeenDuringDelay = $false
    $waitSeconds = if ($WaitForYonderForegroundSeconds -gt 0) { $WaitForYonderForegroundSeconds } else { $StartDelaySeconds }
    if ($waitSeconds -gt 0) {
        $until = [DateTime]::UtcNow.AddSeconds($waitSeconds)
        while ([DateTime]::UtcNow -lt $until) {
            $window = [YonderForegroundProbe]::GetForegroundWindow()
            if ($window -ne [IntPtr]::Zero) {
                $foregroundPid = [uint32]0
                $windowThread = [YonderForegroundProbe]::GetWindowThreadProcessId($window, [ref]$foregroundPid)
                if ($windowThread -ne 0) {
                    try {
                        $foregroundProcess = [System.Diagnostics.Process]::GetProcessById([int]$foregroundPid)
                        if (@('yonder-desktop', 'Yonda') -contains $foregroundProcess.ProcessName) {
                            $yonderSeenDuringDelay = $true
                            if ($WaitForYonderForegroundSeconds -gt 0) { break }
                        }
                    } catch {}
                }
            }
            $remainingMs = [int][Math]::Ceiling(($until - [DateTime]::UtcNow).TotalMilliseconds)
            if ($remainingMs -gt 0) { Start-Sleep -Milliseconds ([Math]::Min(100, $remainingMs)) }
        }
    }
    if ($WaitForYonderForegroundSeconds -gt 0 -and -not $yonderSeenDuringDelay) {
        [pscustomobject]@{
            schema_version = 'yonder-windows-cua-foreground-probe/v1'
            platform = 'windows'
            probe_ready = $true
            target_candidate = $false
            own_application_excluded = $false
            yonder_foreground_seen_during_delay = $false
            sdk_requested = [bool]$VerifySdk
            sdk_read_status = if ($VerifySdk) { 'skipped_target_rejected' } else { 'disabled' }
            window_generation_proven = $false
            admission_ready = $false
            reason = 'yonder_foreground_timeout'
        } | ConvertTo-Json -Compress
        exit 0
    }
    $first = [YonderForegroundProbe]::GetForegroundWindow()
    Start-Sleep -Milliseconds 100
    $second = [YonderForegroundProbe]::GetForegroundWindow()
    $stable = $first -ne [IntPtr]::Zero -and $first -eq $second
    $visible = $false
    $root = $false
    $geometry = $false
    $processAlive = $false
    $otherProcess = $false
    $targetIsYonder = $false
    $processStart = [DateTime]::MinValue
    $integrityRelation = 2
    $ownIntegrityBand = [YonderForegroundProbe]::IntegrityBand([uint32]$PID)
    $targetIntegrityBand = 'unreadable'
    $inputDesktop = [YonderForegroundProbe]::CurrentThreadOnInputDesktop()
    if ($stable) {
        $visible = [YonderForegroundProbe]::IsWindowVisible($second)
        $root = [YonderForegroundProbe]::GetAncestor($second, 2) -eq $second
        $pidValue = [uint32]0
        $threadId = [YonderForegroundProbe]::GetWindowThreadProcessId($second, [ref]$pidValue)
        $otherProcess = $threadId -ne 0 -and $pidValue -ne [uint32]$PID
        if ($otherProcess) {
            try {
                $process = [System.Diagnostics.Process]::GetProcessById([int]$pidValue)
                $processStart = $process.StartTime
                $processAlive = -not $process.HasExited -and $processStart -ne [DateTime]::MinValue
                $targetIsYonder = @('yonder-desktop', 'Yonda') -contains $process.ProcessName
            } catch { $processAlive = $false }
            $integrityRelation = [YonderForegroundProbe]::CompareIntegrity($pidValue, [uint32]$PID)
            $targetIntegrityBand = [YonderForegroundProbe]::IntegrityBand($pidValue)
        }
        $rect = New-Object YonderForegroundProbe+Rect
        if ([YonderForegroundProbe]::GetWindowRect($second, [ref]$rect)) {
            $geometry = $rect.Right -gt $rect.Left -and $rect.Bottom -gt $rect.Top
        }
    }
    if ($IntegrityFault -eq 'unavailable') { $integrityRelation = 2 }
    if ($IntegrityFault -eq 'higher') { $integrityRelation = 1 }
    $integrityReadable = $integrityRelation -ne 2
    $integrityPermitted = $integrityReadable -and $integrityRelation -le 0
    $baseCandidate = $stable -and $visible -and $root -and $geometry -and $processAlive -and $otherProcess -and $inputDesktop -and -not $targetIsYonder
    $candidate = $baseCandidate -and $integrityPermitted
    $sdkStatus = if ($VerifySdk) { 'skipped_target_rejected' } else { 'disabled' }
    $sdkMatched = $false
    $sdkObserved = $false
    $targetStillStable = $false
    $sdkListPayloadKeys = @()
    $sdkFirstWindowKeys = @()
    $sdkListedCount = 0
    $sdkPidMatchCount = 0
    $sdkIdMatchCount = 0
    if ($VerifySdk -and $candidate) {
        $sdkStatus = 'unavailable'
        $node = Join-Path $env:LOCALAPPDATA 'Yonder\Toolchains\node-v24.22.1-win-x64\node.exe'
        $sdk = Join-Path $PSScriptRoot '..\..\apps\desktop\cua\node_modules\@trycua\cua-driver\dist\index.js'
        $script = Join-Path $PSScriptRoot 'sdk-target-read.mjs'
        if ((Test-Path $node) -and (Test-Path $sdk)) {
            $start = New-Object System.Diagnostics.ProcessStartInfo
            $start.FileName = $node
            $start.Arguments = ('"{0}" "{1}"' -f $script, (Resolve-Path $sdk).Path)
            $start.UseShellExecute = $false
            $start.RedirectStandardInput = $true
            $start.RedirectStandardOutput = $true
            $start.RedirectStandardError = $true
            $start.CreateNoWindow = $true
            $child = New-Object System.Diagnostics.Process
            $child.StartInfo = $start
            try {
                if ($child.Start()) {
                    $child.StandardInput.WriteLine((@{ pid = [int64]$pidValue; window_id = $second.ToInt64() } | ConvertTo-Json -Compress))
                    $child.StandardInput.Close()
                    if ($child.WaitForExit(20000)) {
                        $reply = $child.StandardOutput.ReadToEnd() | ConvertFrom-Json
                        if ($child.ExitCode -eq 0 -and $reply.schema_version -eq 'yonder-windows-cua-sdk-target-read/v1') {
                            $sdkStatus = [string]$reply.sdk_read_status
                            $sdkMatched = [bool]$reply.listed_matching_window
                            $sdkObserved = [bool]$reply.observe_ok
                            $sdkListPayloadKeys = @($reply.list_payload_keys)
                            $sdkFirstWindowKeys = @($reply.first_window_keys)
                            $sdkListedCount = [int]$reply.listed_count
                            $sdkPidMatchCount = [int]$reply.pid_match_count
                            $sdkIdMatchCount = [int]$reply.id_match_count
                        }
                    } else {
                        $child.Kill()
                        $child.WaitForExit()
                        $sdkStatus = 'timeout'
                    }
                }
            } catch { $sdkStatus = 'unavailable' } finally { $child.Dispose() }
        }
        $after = [YonderForegroundProbe]::GetForegroundWindow()
        if ($after -eq $second -and $after -ne [IntPtr]::Zero) {
            $afterPid = [uint32]0
            $afterThread = [YonderForegroundProbe]::GetWindowThreadProcessId($after, [ref]$afterPid)
            if ($afterThread -ne 0 -and $afterPid -eq $pidValue) {
                try {
                    $afterProcess = [System.Diagnostics.Process]::GetProcessById([int]$afterPid)
                    $targetStillStable = -not $afterProcess.HasExited -and $afterProcess.StartTime -eq $processStart
                } catch { $targetStillStable = $false }
            }
        }
    }
    [pscustomobject]@{
        schema_version = 'yonder-windows-cua-foreground-probe/v1'
        platform = 'windows'
        probe_ready = $true
        target_candidate = [bool]$candidate
        stable_read = [bool]$stable
        visible = [bool]$visible
        root_window = [bool]$root
        nonempty_bounds = [bool]$geometry
        process_instance_readable = [bool]$processAlive
        own_application_excluded = [bool]$targetIsYonder
        yonder_foreground_seen_during_delay = [bool]$yonderSeenDuringDelay
        input_desktop_checked = [bool]$inputDesktop
        integrity_readable = [bool]$integrityReadable
        own_integrity_band = $ownIntegrityBand
        target_integrity_band = $targetIntegrityBand
        target_higher_integrity = [bool]($integrityRelation -eq 1)
        integrity_permitted = [bool]$integrityPermitted
        integrity_fault_injected = $IntegrityFault
        window_generation_proven = $false
        sdk_requested = [bool]$VerifySdk
        sdk_read_status = $sdkStatus
        sdk_list_payload_keys = $sdkListPayloadKeys
        sdk_first_window_keys = $sdkFirstWindowKeys
        sdk_listed_count = $sdkListedCount
        sdk_pid_match_count = $sdkPidMatchCount
        sdk_id_match_count = $sdkIdMatchCount
        sdk_list_match_raw = [bool]$sdkMatched
        sdk_observe_call_ok_raw = [bool]$sdkObserved
        sdk_target_match = [bool]($sdkMatched -and $targetStillStable)
        sdk_observe_ok = [bool]($sdkObserved -and $targetStillStable)
        target_still_stable = [bool]$targetStillStable
        target_stability_unproven_after_sdk = [bool]($VerifySdk -and $candidate -and -not $targetStillStable)
        admission_ready = $false
        reason = if ($VerifySdk -and $candidate -and -not $targetStillStable) { 'target_unstable_after_sdk' } elseif ($candidate) { 'candidate_only' } elseif ($targetIsYonder) { 'own_application' } elseif (-not $baseCandidate) { 'target_unavailable' } elseif ($integrityRelation -eq 1) { 'higher_integrity' } else { 'integrity_unavailable' }
    } | ConvertTo-Json -Compress
} catch {
    [pscustomobject]@{
        schema_version = 'yonder-windows-cua-foreground-probe/v1'
        platform = 'windows'
        probe_ready = $false
        target_candidate = $false
        stable_read = $false
        input_desktop_checked = $false
        window_generation_proven = $false
        admission_ready = $false
        reason = 'probe_error'
    } | ConvertTo-Json -Compress
    exit 1
}
