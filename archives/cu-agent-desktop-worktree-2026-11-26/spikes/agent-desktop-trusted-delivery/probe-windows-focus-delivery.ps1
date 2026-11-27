# CU-S7 自建窗口物理输入交付诊断；绝不针对真实应用。
$ErrorActionPreference = 'Stop'
$source = @'
using System;
using System.Runtime.InteropServices;

public static class YonderFocusDeliveryNative {
    [StructLayout(LayoutKind.Sequential)]
    public struct KeyboardInput {
        public ushort VirtualKey;
        public ushort Scan;
        public uint Flags;
        public uint Time;
        public UIntPtr Extra;
    }
    [StructLayout(LayoutKind.Explicit, Size = 32)]
    public struct InputData {
        [FieldOffset(0)] public KeyboardInput Keyboard;
    }
    [StructLayout(LayoutKind.Sequential)]
    public struct Input {
        public uint Type;
        public InputData Data;
    }
    [DllImport("user32.dll")]
    public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool SetForegroundWindow(IntPtr window);
    [DllImport("user32.dll", SetLastError = true)]
    public static extern uint SendInput(uint count, Input[] inputs, int size);
    public static uint SendFixedUnicodeKey() {
        var down = new Input { Type = 1, Data = new InputData {
            Keyboard = new KeyboardInput { Scan = 0x58, Flags = 0x0004 } } };
        var up = new Input { Type = 1, Data = new InputData {
            Keyboard = new KeyboardInput { Scan = 0x58, Flags = 0x0004 | 0x0002 } } };
        return SendInput(2, new[] { down, up }, Marshal.SizeOf(typeof(Input)));
    }
}
'@

$form = $null
try {
    Add-Type -TypeDefinition $source -ErrorAction Stop
    Add-Type -AssemblyName System.Windows.Forms
    $form = New-Object System.Windows.Forms.Form
    $form.Text = 'Yonder controlled delivery fixture'
    $form.Width = 340
    $form.Height = 140
    $form.StartPosition = 'Manual'
    $form.Left = 80
    $form.Top = 80
    $form.ShowInTaskbar = $false
    $target = New-Object System.Windows.Forms.TextBox
    $target.Name = 'target'
    $target.Left = 20
    $target.Top = 20
    $target.Width = 280
    $decoy = New-Object System.Windows.Forms.TextBox
    $decoy.Name = 'decoy'
    $decoy.Left = 20
    $decoy.Top = 60
    $decoy.Width = 280
    $form.Controls.Add($target)
    $form.Controls.Add($decoy)
    $form.Show()
    [void]$form.Activate()
    [void][YonderFocusDeliveryNative]::SetForegroundWindow($form.Handle)
    Start-Sleep -Milliseconds 150
    [void]$target.Focus()
    [System.Windows.Forms.Application]::DoEvents()
    $fixtureForeground = [YonderFocusDeliveryNative]::GetForegroundWindow() -eq $form.Handle
    $targetFocusedBefore = $target.Focused
    if (-not ($fixtureForeground -and $targetFocusedBefore)) {
        [pscustomobject]@{
            schema_version = 'yonder-windows-focus-delivery-diagnostic/v1'
            platform = 'windows'
            fixture_foreground = $fixtureForeground
            preflight_target_focused = $targetFocusedBefore
            input_sent = $false
            reason = 'fixture_not_foreground'
            admission_ready = $false
        } | ConvertTo-Json -Compress
        exit 0
    }
    [void]$decoy.Focus()
    [System.Windows.Forms.Application]::DoEvents()
    $focusChanged = $decoy.Focused -and -not $target.Focused
    $stillForeground = [YonderFocusDeliveryNative]::GetForegroundWindow() -eq $form.Handle
    $sent = [uint32]0
    $lastError = 0
    if ($focusChanged -and $stillForeground) {
        $sent = [YonderFocusDeliveryNative]::SendFixedUnicodeKey()
        $lastError = [Runtime.InteropServices.Marshal]::GetLastWin32Error()
        Start-Sleep -Milliseconds 150
        [System.Windows.Forms.Application]::DoEvents()
    }
    [pscustomobject]@{
        schema_version = 'yonder-windows-focus-delivery-diagnostic/v1'
        platform = 'windows'
        fixture_foreground = $fixtureForeground
        preflight_target_focused = $targetFocusedBefore
        focus_changed_before_send = $focusChanged
        fixture_foreground_at_send = $stillForeground
        send_input_events = $sent
        input_struct_size = [Runtime.InteropServices.Marshal]::SizeOf([type][YonderFocusDeliveryNative+Input])
        send_input_error = if ($sent -eq 2) { 0 } else { $lastError }
        target_character_count = $target.TextLength
        decoy_character_count = $decoy.TextLength
        unbound_delivery_to_decoy = $sent -eq 2 -and $target.TextLength -eq 0 -and $decoy.TextLength -eq 1
        admission_ready = $false
    } | ConvertTo-Json -Compress
} catch {
    [pscustomobject]@{
        schema_version = 'yonder-windows-focus-delivery-diagnostic/v1'
        platform = 'windows'
        probe_ready = $false
        reason = [string]$_.Exception.GetType().Name
        admission_ready = $false
    } | ConvertTo-Json -Compress
    exit 1
} finally {
    if ($null -ne $form) { $form.Close(); $form.Dispose() }
}
