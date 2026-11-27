param([ValidateRange(500, 30000)][int]$DurationMs = 3000, [switch]$InjectF24, [switch]$DetachHook)
# CU-S6 Raw Input 对照；故障模式仅发送一次 F24 抬键，不发送正文或鼠标动作。
$ErrorActionPreference = 'Stop'

$native = @'
using System;
using System.Runtime.InteropServices;
using System.Windows.Forms;

public sealed class YonderRawInputProbe : NativeWindow, IDisposable {
    [StructLayout(LayoutKind.Sequential)]
    private struct RawInputDevice {
        public ushort UsagePage;
        public ushort Usage;
        public uint Flags;
        public IntPtr Target;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct RawInputHeader {
        public uint Type;
        public uint Size;
        public IntPtr Device;
        public IntPtr WParam;
    }

    [DllImport("user32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool RegisterRawInputDevices(RawInputDevice[] devices, uint count, uint size);

    [DllImport("user32.dll", SetLastError = true)]
    private static extern uint GetRawInputData(IntPtr handle, uint command, out RawInputHeader header, ref uint size, uint headerSize);

    public int KeyboardCount { get; private set; }
    public int KeyboardNullDeviceCount { get; private set; }
    public int KeyboardNonNullDeviceCount { get; private set; }
    public int MouseCount { get; private set; }
    public int InvalidCount { get; private set; }

    public YonderRawInputProbe() {
        var window = new CreateParams();
        window.Caption = "Yonder Raw Input Diagnostic";
        window.X = -32000;
        window.Y = -32000;
        window.Width = 1;
        window.Height = 1;
        CreateHandle(window);
        var devices = new[] {
            new RawInputDevice { UsagePage = 1, Usage = 2, Flags = 0x100, Target = Handle },
            new RawInputDevice { UsagePage = 1, Usage = 6, Flags = 0x100, Target = Handle },
        };
        if (!RegisterRawInputDevices(devices, 2, (uint)Marshal.SizeOf(typeof(RawInputDevice))))
            throw new InvalidOperationException("raw_registration_failed");
    }

    protected override void WndProc(ref Message message) {
        if (message.Msg == 0x00ff) {
            uint size = (uint)Marshal.SizeOf(typeof(RawInputHeader));
            RawInputHeader header;
            uint copied = GetRawInputData(message.LParam, 0x10000005, out header, ref size, size);
            if (copied != size) InvalidCount++;
            else if (header.Type == 0) MouseCount++;
            else if (header.Type == 1) {
                KeyboardCount++;
                if (header.Device == IntPtr.Zero) KeyboardNullDeviceCount++;
                else KeyboardNonNullDeviceCount++;
            }
        }
        base.WndProc(ref message);
    }

    public void Run(int durationMs) {
        using (var timer = new Timer()) {
            timer.Interval = durationMs;
            timer.Tick += delegate { Application.ExitThread(); };
            timer.Start();
            Application.Run();
        }
    }

    public void Dispose() {
        var devices = new[] {
            new RawInputDevice { UsagePage = 1, Usage = 2, Flags = 1, Target = IntPtr.Zero },
            new RawInputDevice { UsagePage = 1, Usage = 6, Flags = 1, Target = IntPtr.Zero },
        };
        RegisterRawInputDevices(devices, 2, (uint)Marshal.SizeOf(typeof(RawInputDevice)));
        DestroyHandle();
    }
}
'@

function Start-ProbeProcess([string]$path, [string]$arguments) {
    $start = New-Object System.Diagnostics.ProcessStartInfo
    $start.FileName = $path
    $start.Arguments = $arguments
    $start.UseShellExecute = $false
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.CreateNoWindow = $true
    $child = New-Object System.Diagnostics.Process
    $child.StartInfo = $start
    if (-not $child.Start()) { throw 'child_start_failed' }
    return $child
}

$probe = $null
$observer = $null
$injector = $null
try {
    if ($InjectF24 -and $DetachHook) { throw 'incompatible_modes' }
    if ($DetachHook -and $DurationMs -lt 1500) { throw 'detach_requires_1500ms' }
    Add-Type -TypeDefinition $native -ReferencedAssemblies System.Windows.Forms
    $probe = New-Object YonderRawInputProbe
    if ($InjectF24 -or $DetachHook) {
        $binaryDir = (Resolve-Path (Join-Path $PSScriptRoot '..\agent-desktop-driver\target\debug')).Path
    }
    if ($InjectF24) {
        $observer = Start-ProbeProcess (Join-Path $binaryDir 'native-input-observer-probe.exe') ([string]$DurationMs)
        $injector = Start-ProbeProcess (Join-Path $binaryDir 'native-input-injector-probe.exe') '--delay-ms 500'
    }
    if ($DetachHook) {
        $observer = Start-ProbeProcess (Join-Path $binaryDir 'native-input-observer-probe.exe') '500 --detach-observer'
    }
    $probe.Run($DurationMs)
    $sent = $false
    $hookUnknown = 0
    $hookDetached = $false
    $hookSawDetachedInjection = $false
    if ($InjectF24) {
        if (-not $injector.WaitForExit(10000) -or -not $observer.WaitForExit(10000)) { throw 'child_timeout' }
        $sentResult = $injector.StandardOutput.ReadToEnd() | ConvertFrom-Json
        $observedResult = $observer.StandardOutput.ReadToEnd() | ConvertFrom-Json
        if ($injector.ExitCode -ne 0 -or $observer.ExitCode -ne 0) { throw 'child_failed' }
        $sent = [bool]$sentResult.sent
        $hookUnknown = [int]$observedResult.unknown_injected_events_observed
    }
    if ($DetachHook) {
        if (-not $observer.WaitForExit(10000)) { throw 'observer_timeout' }
        $observedResult = $observer.StandardOutput.ReadToEnd() | ConvertFrom-Json
        if ($observer.ExitCode -ne 0) { throw 'observer_failed' }
        $sent = [bool]$observedResult.detached_injection_sent
        $hookDetached = [bool]$observedResult.hooks_detached_for_diagnostic
        $hookSawDetachedInjection = [bool]$observedResult.detached_injection_observed
        $hookUnknown = [int]$observedResult.unknown_injected_events_observed
    }
    [pscustomobject]@{
        schema_version = 'yonder-windows-raw-input-diagnostic/v1'
        platform = 'windows'
        registration_succeeded = $true
        duration_ms = $DurationMs
        injection_requested = [bool]($InjectF24 -or $DetachHook)
        injection_sent = $sent
        hook_unknown_injected_events = $hookUnknown
        hook_detached_for_diagnostic = $hookDetached
        hook_saw_detached_injection = $hookSawDetachedInjection
        cross_channel_discrepancy_candidate = [bool]($DetachHook -and $hookDetached -and $sent -and -not $hookSawDetachedInjection -and $probe.KeyboardNullDeviceCount -gt 0)
        raw_keyboard_events = $probe.KeyboardCount
        raw_keyboard_null_device_events = $probe.KeyboardNullDeviceCount
        raw_keyboard_nonnull_device_events = $probe.KeyboardNonNullDeviceCount
        raw_mouse_events = $probe.MouseCount
        raw_header_errors = $probe.InvalidCount
        physical_source_proven = $false
        hook_health_proven = $false
        admission_ready = $false
    } | ConvertTo-Json -Compress
} catch {
    [pscustomobject]@{
        schema_version = 'yonder-windows-raw-input-diagnostic/v1'
        platform = 'windows'
        probe_ready = $false
        reason = [string]$_.Exception.Message
        admission_ready = $false
    } | ConvertTo-Json -Compress
    exit 1
} finally {
    if ($null -ne $probe) { $probe.Dispose() }
    foreach ($child in @($injector, $observer)) {
        if ($null -ne $child) {
            if (-not $child.HasExited) { $child.Kill(); $child.WaitForExit() }
            $child.Dispose()
        }
    }
}
