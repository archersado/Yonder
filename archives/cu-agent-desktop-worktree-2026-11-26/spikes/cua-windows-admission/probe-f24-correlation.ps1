param([switch]$DetachHook)
# CU-S6 隔离诊断：只记录受控 F24 抬键的跨通道计数与时间差，不记录其他输入。
$ErrorActionPreference = 'Stop'
$source = @'
using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Windows.Forms;

public sealed class YonderF24Correlation : NativeWindow, IDisposable {
    [StructLayout(LayoutKind.Sequential)]
    private struct RawDevice { public ushort Page; public ushort Usage; public uint Flags; public IntPtr Target; }
    [StructLayout(LayoutKind.Sequential)]
    private struct RawHeader { public uint Type; public uint Size; public IntPtr Device; public IntPtr WParam; }
    [StructLayout(LayoutKind.Sequential)]
    private struct KbdHook { public uint Vk; public uint Scan; public uint Flags; public uint Time; public UIntPtr Extra; }
    private delegate IntPtr HookProc(int code, IntPtr wparam, IntPtr lparam);
    [DllImport("user32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool RegisterRawInputDevices(RawDevice[] devices, uint count, uint size);
    [DllImport("user32.dll", SetLastError = true)]
    private static extern uint GetRawInputData(IntPtr handle, uint command, IntPtr data, ref uint size, uint headerSize);
    [DllImport("user32.dll", SetLastError = true)]
    private static extern IntPtr SetWindowsHookEx(int id, HookProc proc, IntPtr module, uint thread);
    [DllImport("user32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool UnhookWindowsHookEx(IntPtr hook);
    [DllImport("user32.dll")]
    private static extern IntPtr CallNextHookEx(IntPtr hook, int code, IntPtr wparam, IntPtr lparam);

    private HookProc callback;
    private IntPtr hook;
    private long hookTick;
    private long rawTick;
    public int HookF24Up { get; private set; }
    public int RawF24Up { get; private set; }
    public int RawErrors { get; private set; }
    public bool HookDetached { get; private set; }
    public bool HookInjectedFlag { get; private set; }

    public YonderF24Correlation() {
        var cp = new CreateParams(); cp.Caption = "Yonder F24 Correlation Diagnostic";
        cp.X = -32000; cp.Y = -32000; cp.Width = 1; cp.Height = 1;
        CreateHandle(cp);
        var devices = new[] { new RawDevice { Page = 1, Usage = 6, Flags = 0x100, Target = Handle } };
        if (!RegisterRawInputDevices(devices, 1, (uint)Marshal.SizeOf(typeof(RawDevice))))
            throw new InvalidOperationException("raw_registration_failed");
        callback = OnKeyboard;
        hook = SetWindowsHookEx(13, callback, IntPtr.Zero, 0);
        if (hook == IntPtr.Zero) throw new InvalidOperationException("hook_registration_failed");
    }

    private IntPtr OnKeyboard(int code, IntPtr wparam, IntPtr lparam) {
        if (code >= 0 && wparam.ToInt64() == 0x101) {
            var key = (KbdHook)Marshal.PtrToStructure(lparam, typeof(KbdHook));
            if (key.Vk == 0x87) {
                HookF24Up++;
                hookTick = Stopwatch.GetTimestamp();
                HookInjectedFlag = (key.Flags & 0x10) != 0;
            }
        }
        return CallNextHookEx(hook, code, wparam, lparam);
    }

    protected override void WndProc(ref Message message) {
        if (message.Msg == 0xff) {
            uint size = 0;
            uint headerSize = (uint)Marshal.SizeOf(typeof(RawHeader));
            uint first = GetRawInputData(message.LParam, 0x10000003, IntPtr.Zero, ref size, headerSize);
            if (first != 0 || size < headerSize + 16 || size > 4096) { RawErrors++; base.WndProc(ref message); return; }
            IntPtr buffer = Marshal.AllocHGlobal((int)size);
            try {
                uint copied = GetRawInputData(message.LParam, 0x10000003, buffer, ref size, headerSize);
                if (copied != size) { RawErrors++; }
                else {
                    var header = (RawHeader)Marshal.PtrToStructure(buffer, typeof(RawHeader));
                    int offset = (int)headerSize;
                    int vk = (ushort)Marshal.ReadInt16(buffer, offset + 6);
                    int keyMessage = Marshal.ReadInt32(buffer, offset + 8);
                    if (header.Type == 1 && vk == 0x87 && keyMessage == 0x101) {
                        RawF24Up++;
                        rawTick = Stopwatch.GetTimestamp();
                    }
                }
            } finally { Marshal.FreeHGlobal(buffer); }
        }
        base.WndProc(ref message);
    }

    public void Detach() {
        if (hook != IntPtr.Zero && UnhookWindowsHookEx(hook)) { hook = IntPtr.Zero; HookDetached = true; }
    }
    public double? PairLatencyMs {
        get {
            if (HookF24Up != 1 || RawF24Up != 1) return null;
            return Math.Abs((rawTick - hookTick) * 1000.0 / Stopwatch.Frequency);
        }
    }
    public void Run(bool detach) {
        using (var timer = new Timer()) {
            timer.Interval = 500;
            int ticks = 0;
            timer.Tick += delegate {
                ticks++;
                if (detach && ticks == 1) Detach();
                if (ticks >= 5) Application.ExitThread();
            };
            timer.Start(); Application.Run();
        }
    }
    public void Dispose() {
        if (hook != IntPtr.Zero) { UnhookWindowsHookEx(hook); hook = IntPtr.Zero; }
        var devices = new[] { new RawDevice { Page = 1, Usage = 6, Flags = 1, Target = IntPtr.Zero } };
        RegisterRawInputDevices(devices, 1, (uint)Marshal.SizeOf(typeof(RawDevice)));
        DestroyHandle();
    }
}
'@

$probe = $null
$injector = $null
try {
    Add-Type -TypeDefinition $source -ReferencedAssemblies System.Windows.Forms
    $probe = New-Object YonderF24Correlation
    $binary = Join-Path $PSScriptRoot '..\agent-desktop-driver\target\debug\native-input-injector-probe.exe'
    if (-not (Test-Path $binary)) { throw 'injector_missing' }
    $start = New-Object System.Diagnostics.ProcessStartInfo
    $start.FileName = (Resolve-Path $binary).Path
    $start.Arguments = '--delay-ms 1000'
    $start.UseShellExecute = $false
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.CreateNoWindow = $true
    $injector = New-Object System.Diagnostics.Process
    $injector.StartInfo = $start
    if (-not $injector.Start()) { throw 'injector_start_failed' }
    $probe.Run([bool]$DetachHook)
    if (-not $injector.WaitForExit(5000)) { throw 'injector_timeout' }
    $sentResult = $injector.StandardOutput.ReadToEnd() | ConvertFrom-Json
    if ($injector.ExitCode -ne 0 -or -not $sentResult.sent) { throw 'injector_failed' }
    $latency = $probe.PairLatencyMs
    [pscustomobject]@{
        schema_version = 'yonder-windows-f24-correlation-diagnostic/v1'
        platform = 'windows'
        injection_sent = $true
        hook_detach_requested = [bool]$DetachHook
        hook_detached = $probe.HookDetached
        hook_f24_up_count = $probe.HookF24Up
        raw_f24_up_count = $probe.RawF24Up
        hook_injected_flag = $probe.HookInjectedFlag
        raw_errors = $probe.RawErrors
        pair_within_250ms = [bool]($null -ne $latency -and $latency -le 250)
        pair_latency_ms = $latency
        hook_health_proven = $false
        source_attribution_proven = $false
        admission_ready = $false
    } | ConvertTo-Json -Compress
} catch {
    [pscustomobject]@{ schema_version = 'yonder-windows-f24-correlation-diagnostic/v1'; platform = 'windows'; probe_ready = $false; reason = [string]$_.Exception.Message; admission_ready = $false } | ConvertTo-Json -Compress
    exit 1
} finally {
    if ($null -ne $injector) {
        if (-not $injector.HasExited) { $injector.Kill(); $injector.WaitForExit() }
        $injector.Dispose()
    }
    if ($null -ne $probe) { $probe.Dispose() }
}
