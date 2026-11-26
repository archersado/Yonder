param(
    [string]$Executable = '',
    [ValidateSet(96, 192)]
    [int]$TargetDpi = 192
)

$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName UIAutomationClient
Add-Type @'
using System;
using System.Runtime.InteropServices;
using System.Text;

public static class YonderRegionPreviewProbe
{
    public delegate bool EnumWindowsProc(IntPtr handle, IntPtr parameter);
    public delegate bool EnumMonitorsProc(IntPtr monitor, IntPtr deviceContext, ref Rect bounds, IntPtr parameter);
    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumWindowsProc callback, IntPtr parameter);
    [DllImport("user32.dll")] public static extern bool EnumDisplayMonitors(IntPtr deviceContext, IntPtr clip, EnumMonitorsProc callback, IntPtr parameter);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr handle);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr handle, out uint processId);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr handle, StringBuilder text, int count);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr handle, out Rect rect);
    [DllImport("user32.dll")] public static extern uint GetDpiForWindow(IntPtr handle);
    [DllImport("user32.dll", CharSet = CharSet.Auto)] public static extern bool GetMonitorInfo(IntPtr monitor, ref MonitorInfo info);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr handle, IntPtr after, int x, int y, int width, int height, uint flags);
    [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr context);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern void mouse_event(uint flags, uint dx, uint dy, uint data, UIntPtr extraInfo);

    [StructLayout(LayoutKind.Sequential)] public struct Rect { public int Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Auto)] public struct MonitorInfo { public int Size; public Rect Monitor; public Rect Work; public uint Flags; }

    public static IntPtr FindWindow(uint expectedProcessId, string expectedTitle, bool requireFullScreen)
    {
        IntPtr result = IntPtr.Zero;
        EnumWindows((handle, parameter) => {
            uint processId;
            GetWindowThreadProcessId(handle, out processId);
            if (processId != expectedProcessId || !IsWindowVisible(handle)) return true;
            var title = new StringBuilder(256);
            GetWindowText(handle, title, title.Capacity);
            if (!title.ToString().StartsWith(expectedTitle)) return true;
            Rect rect;
            if (!GetWindowRect(handle, out rect)) return true;
            var width = rect.Right - rect.Left;
            var height = rect.Bottom - rect.Top;
            if (requireFullScreen && (width < 1000 || height < 700)) return true;
            if (!requireFullScreen && (width < 420 || height < 500 || width > 1400 || height > 1400)) return true;
            result = handle;
            return false;
        }, IntPtr.Zero);
        return result;
    }

    public static int[] Bounds(IntPtr handle)
    {
        Rect rect;
        if (handle == IntPtr.Zero || !GetWindowRect(handle, out rect)) return null;
        return new[] { rect.Left, rect.Top, rect.Right - rect.Left, rect.Bottom - rect.Top };
    }

    public static uint Dpi(IntPtr handle)
    {
        return handle == IntPtr.Zero ? 0 : GetDpiForWindow(handle);
    }

    public static void UsePerMonitorV2()
    {
        SetThreadDpiAwarenessContext(new IntPtr(-4));
    }

    public static int[] MonitorBounds()
    {
        var bounds = new System.Collections.Generic.List<int>();
        EnumDisplayMonitors(IntPtr.Zero, IntPtr.Zero, (IntPtr handle, IntPtr deviceContext, ref Rect monitorRect, IntPtr parameter) => {
            MonitorInfo info = new MonitorInfo();
            info.Size = Marshal.SizeOf(info);
            if (GetMonitorInfo(handle, ref info)) {
                bounds.AddRange(new[] { info.Monitor.Left, info.Monitor.Top, info.Monitor.Right - info.Monitor.Left, info.Monitor.Bottom - info.Monitor.Top });
            }
            return true;
        }, IntPtr.Zero);
        return bounds.ToArray();
    }

    public static bool MoveTo(IntPtr handle, int x, int y)
    {
        return SetWindowPos(handle, IntPtr.Zero, x, y, 0, 0, 0x0001 | 0x0004 | 0x0010);
    }

    public static void Drag(int startX, int startY, int endX, int endY)
    {
        SetCursorPos(startX, startY);
        mouse_event(0x0002, 0, 0, 0, UIntPtr.Zero);
        for (int step = 1; step <= 12; step++) {
            SetCursorPos(startX + (endX - startX) * step / 12, startY + (endY - startY) * step / 12);
            System.Threading.Thread.Sleep(20);
        }
        mouse_event(0x0004, 0, 0, 0, UIntPtr.Zero);
    }

    public static void Click(int x, int y)
    {
        SetCursorPos(x, y);
        System.Threading.Thread.Sleep(250);
        mouse_event(0x0002, 0, 0, 0, UIntPtr.Zero);
        mouse_event(0x0004, 0, 0, 0, UIntPtr.Zero);
    }
}
'@

[YonderRegionPreviewProbe]::UsePerMonitorV2()

if ([string]::IsNullOrWhiteSpace($Executable)) {
    $Executable = Join-Path $PSScriptRoot '..\..\..\..\target\debug\yonder-desktop.exe'
}
if (-not (Test-Path -LiteralPath $Executable -PathType Leaf)) { throw 'Windows desktop executable was not found' }
$resolvedExecutable = (Resolve-Path -LiteralPath $Executable).Path
$registerAgentExe = Join-Path (Split-Path -Parent $resolvedExecutable) 'examples\register-agent.exe'
if (-not (Test-Path -LiteralPath $registerAgentExe -PathType Leaf)) { throw 'Register-agent fixture was not found' }
$applicationData = Join-Path $env:APPDATA 'com.yonder.desktop'
$agentId = 'cx-s2-win-' + [guid]::NewGuid().ToString('N').Substring(0, 12)
$sessionId = 'session-' + [guid]::NewGuid().ToString('N').Substring(0, 12)
$pipeName = 'com.yonder.desktop.agent'
$existing = @(Get-CimInstance Win32_Process -Filter "Name='yonder-desktop.exe'" | Where-Object { $_.ExecutablePath -eq $resolvedExecutable })
if ($existing.Count -gt 0) { throw "Existing Yonder process detected: $($existing.ProcessId -join ',')" }

$testRoot = Join-Path $env:TEMP ('yonder-cx-s2-preview-' + [guid]::NewGuid().ToString('N'))
$roaming = Join-Path $testRoot 'Roaming'
$local = Join-Path $testRoot 'Local'
New-Item -ItemType Directory -Path $roaming, $local | Out-Null

$background = New-Object Windows.Forms.Form
$background.FormBorderStyle = [Windows.Forms.FormBorderStyle]::None
$background.StartPosition = [Windows.Forms.FormStartPosition]::Manual
$background.Bounds = [Windows.Forms.Screen]::PrimaryScreen.WorkingArea
$background.BackColor = [Drawing.Color]::FromArgb(255, 24, 220, 96)
$background.ShowInTaskbar = $false
$background.Text = 'Yonder controlled region preview background'

$process = $null
$pipe = $null
$reader = $null
$writer = $null
$bitmap = $null
$graphics = $null
$result = [ordered]@{ platform = 'windows'; change = 'cx-s2-windows-attachment-delivery'; stage = 'product-e2e' }
try {
    & $registerAgentExe $applicationData $agentId | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Controlled agent registration failed' }
    $background.Show()
    $background.Refresh()
    [Windows.Forms.Application]::DoEvents()

    $start = New-Object Diagnostics.ProcessStartInfo
    $start.FileName = $resolvedExecutable
    $start.WorkingDirectory = Split-Path -Parent $resolvedExecutable
    $start.UseShellExecute = $false
    $start.RedirectStandardError = $true
    $start.EnvironmentVariables['APPDATA'] = $roaming
    $start.EnvironmentVariables['LOCALAPPDATA'] = $local
    $process = [Diagnostics.Process]::Start($start)

    $deadline = [DateTime]::UtcNow.AddSeconds(30)
    $pet = $null
    do {
        if ($process.HasExited) { throw "Yonder exited early, code=$($process.ExitCode)" }
        $process.Refresh()
        if ($process.MainWindowHandle -ne [IntPtr]::Zero) {
            $pet = [Windows.Automation.AutomationElement]::FromHandle($process.MainWindowHandle)
        }
        if (-not $pet) { Start-Sleep -Milliseconds 250 }
    } while (-not $pet -and [DateTime]::UtcNow -lt $deadline)
    if (-not $pet) { throw 'Yonder main window was not found in 30 seconds' }

    $pipe = [IO.Pipes.NamedPipeClientStream]::new('.', $pipeName, [IO.Pipes.PipeDirection]::InOut, [IO.Pipes.PipeOptions]::Asynchronous)
    $pipe.Connect(30000)
    $encoding = [Text.UTF8Encoding]::new($false)
    $reader = [IO.StreamReader]::new($pipe, $encoding, $false, 65536, $true)
    $writer = [IO.StreamWriter]::new($pipe, $encoding, 65536, $true)
    $writer.AutoFlush = $true
    $deadlineMs = [long](([datetime]::UtcNow - [datetime]'1970-01-01').TotalMilliseconds) + 60000
    $hello = [ordered]@{
        jsonrpc = '2.0'; id = 'hello'; method = 'gateway.hello'; params = [ordered]@{
            agent_id = $agentId; capability = 'task.read'; deadline = $deadlineMs
            protocol_version = [ordered]@{ major = 1; minor = 19 }
            session_id = $sessionId
            offered_capabilities = @('user_input', 'user_input_attachment')
        }
    }
    $writer.WriteLine(($hello | ConvertTo-Json -Compress -Depth 8))
    $helloResponse = $reader.ReadLine() | ConvertFrom-Json
    if ($helloResponse.id -ne 'hello' -or $null -ne $helloResponse.error) { throw 'Controlled agent hello failed' }
    $result.attachment_capability = $true

    Start-Sleep -Seconds 5
    $process.Refresh()
    $petHandle = $process.MainWindowHandle
    $actualDpi = [YonderRegionPreviewProbe]::Dpi($petHandle)
    if ($actualDpi -ne $TargetDpi) {
        $monitors = [YonderRegionPreviewProbe]::MonitorBounds()
        for ($index = 0; $index -lt $monitors.Length; $index += 4) {
            [YonderRegionPreviewProbe]::MoveTo($petHandle, $monitors[$index] + 100, $monitors[$index + 1] + 100) | Out-Null
            Start-Sleep -Seconds 1
            $actualDpi = [YonderRegionPreviewProbe]::Dpi($petHandle)
            if ($actualDpi -eq $TargetDpi) { break }
        }
    }
    if ($actualDpi -ne $TargetDpi) { throw "Requested DPI is unavailable: $TargetDpi" }
    $petBounds = [YonderRegionPreviewProbe]::Bounds($petHandle)
    if (-not $petBounds -or $petBounds[2] -lt 40 -or $petBounds[3] -lt 40) { throw 'Pet window has no usable bounds' }
    $result.dpi = $actualDpi
    $scale = $petBounds[2] / 200.0
    [YonderRegionPreviewProbe]::Click($petBounds[0] + [int](100 * $scale), $petBounds[1] + [int](100 * $scale))
    Start-Sleep -Milliseconds 500
    $petAutomation = [Windows.Automation.AutomationElement]::FromHandle($petHandle)
    $regionCondition = [Windows.Automation.PropertyCondition]::new(
        [Windows.Automation.AutomationElement]::AutomationIdProperty,
        'region-trigger')
    $regionTrigger = $petAutomation.FindFirst([Windows.Automation.TreeScope]::Descendants, $regionCondition)
    if ($regionTrigger) {
        $regionTrigger.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke()
    } else {
        [YonderRegionPreviewProbe]::Click($petBounds[0] + [int](26 * $scale), $petBounds[1] + [int](26 * $scale))
    }

    $selectorHandle = [IntPtr]::Zero
    $deadline = [DateTime]::UtcNow.AddSeconds(10)
    do {
        $selectorHandle = [YonderRegionPreviewProbe]::FindWindow([uint32]$process.Id, 'Yonda', $true)
        if ($selectorHandle -eq [IntPtr]::Zero) { Start-Sleep -Milliseconds 200 }
    } while ($selectorHandle -eq [IntPtr]::Zero -and [DateTime]::UtcNow -lt $deadline)
    if ($selectorHandle -eq [IntPtr]::Zero) { throw 'Full-screen region window was not found' }
    $selectorBounds = [YonderRegionPreviewProbe]::Bounds($selectorHandle)
    Start-Sleep -Milliseconds 750

    $startX = $selectorBounds[0] + [int]($selectorBounds[2] * 0.12)
    $startY = $selectorBounds[1] + [int]($selectorBounds[3] * 0.24)
    $endX = $startX + [int]($selectorBounds[2] * 0.22)
    $endY = $startY + [int]($selectorBounds[3] * 0.18)
    [YonderRegionPreviewProbe]::Drag($startX, $startY, $endX, $endY)

    $reviewHandle = [IntPtr]::Zero
    $deadline = [DateTime]::UtcNow.AddSeconds(15)
    do {
        $reviewHandle = [YonderRegionPreviewProbe]::FindWindow([uint32]$process.Id, 'Yonda', $false)
        if ($reviewHandle -eq [IntPtr]::Zero) { Start-Sleep -Milliseconds 250 }
    } while ($reviewHandle -eq [IntPtr]::Zero -and [DateTime]::UtcNow -lt $deadline)
    if ($reviewHandle -eq [IntPtr]::Zero) { throw 'Region review card was not found' }
    Start-Sleep -Seconds 2

    $reviewBounds = [YonderRegionPreviewProbe]::Bounds($reviewHandle)
    if (-not $reviewBounds) { throw 'Review card has no visible bounds' }
    $reviewScale = $reviewBounds[2] / 440.0
    $reviewAutomation = [Windows.Automation.AutomationElement]::FromHandle($reviewHandle)
    $previewCondition = [Windows.Automation.PropertyCondition]::new(
        [Windows.Automation.AutomationElement]::AutomationIdProperty,
        'preview')
    $previewElement = $reviewAutomation.FindFirst([Windows.Automation.TreeScope]::Descendants, $previewCondition)
    $previewBounds = if ($previewElement) { $previewElement.Current.BoundingRectangle } else { $null }
    # Text-only review hides the image and is shorter. Requiring a visible image
    # accessibility node plus the image layout avoids relying on captured pixels.
    $hasImageLayout = $reviewBounds[3] -ge [int](500 * $reviewScale)
    $result.preview_visible = $hasImageLayout -and $previewElement -and -not $previewElement.Current.IsOffscreen -and $previewBounds.Width -gt 0 -and $previewBounds.Height -gt 0

    $questionCondition = [Windows.Automation.PropertyCondition]::new(
        [Windows.Automation.AutomationElement]::AutomationIdProperty,
        'question')
    $sendCondition = [Windows.Automation.PropertyCondition]::new(
        [Windows.Automation.AutomationElement]::AutomationIdProperty,
        'send')
    $question = $reviewAutomation.FindFirst([Windows.Automation.TreeScope]::Descendants, $questionCondition)
    $send = $reviewAutomation.FindFirst([Windows.Automation.TreeScope]::Descendants, $sendCondition)
    if (-not $question -or -not $send) { throw 'Review form controls were not found' }
    $question.GetCurrentPattern([Windows.Automation.ValuePattern]::Pattern).SetValue('controlled region question')
    Start-Sleep -Milliseconds 250
    $send.GetCurrentPattern([Windows.Automation.InvokePattern]::Pattern).Invoke()

    $attachmentId = $null
    $declaredBytes = 0
    $expectedSequence = 0
    $receivedChunks = 0
    $attachmentBytes = New-Object IO.MemoryStream
    $inputAccepted = $false
    $wireDeadline = [DateTime]::UtcNow.AddSeconds(65)
    while (-not $inputAccepted -and [DateTime]::UtcNow -lt $wireDeadline) {
        $line = $reader.ReadLine()
        if ([string]::IsNullOrWhiteSpace($line)) { throw 'Controlled agent connection closed during delivery' }
        $frame = $line | ConvertFrom-Json
        switch ($frame.method) {
            'agent.attachment.begin' {
                $attachmentId = $frame.params.attachment_id
                $declaredBytes = [int]$frame.params.byte_length
                if ($frame.params.mime -ne 'image/png' -or $frame.params.session_id -ne $sessionId) { throw 'Attachment declaration mismatch' }
            }
            'agent.attachment.chunk' {
                if ($frame.params.attachment_id -ne $attachmentId -or [int]$frame.params.sequence -ne $expectedSequence) { throw 'Attachment chunk order mismatch' }
                $chunk = [Convert]::FromBase64String($frame.params.data_base64)
                $attachmentBytes.Write($chunk, 0, $chunk.Length)
                $expectedSequence++
                $receivedChunks++
            }
            'agent.attachment.finish' {
                if ($frame.params.attachment_id -ne $attachmentId -or $attachmentBytes.Length -ne $declaredBytes) { throw 'Attachment finish mismatch' }
                $attachmentBytes.Position = 0
                $decoded = [Drawing.Image]::FromStream($attachmentBytes, $true, $true)
                $result.agent_decoded_png = $true
                $result.physical_size = [ordered]@{ width = $decoded.Width; height = $decoded.Height }
                $decoded.Dispose()
                $response = [ordered]@{ jsonrpc = '2.0'; id = $frame.id; result = [ordered]@{ accepted = $true } }
                $writer.WriteLine(($response | ConvertTo-Json -Compress -Depth 5))
            }
            'agent.input' {
                if ($frame.params.session_id -ne $sessionId -or $frame.params.attachment_id -ne $attachmentId -or $frame.params.source -ne 'selection') { throw 'Agent input did not reference the delivered attachment' }
                $response = [ordered]@{ jsonrpc = '2.0'; id = $frame.id; result = [ordered]@{ accepted = $true } }
                $writer.WriteLine(($response | ConvertTo-Json -Compress -Depth 5))
                $inputAccepted = $true
            }
        }
    }
    if (-not $inputAccepted) { throw 'Agent input was not received before the deadline' }
    $result.attachment_bytes = $attachmentBytes.Length
    $result.attachment_chunks = $receivedChunks
    $result.attachment_mime = 'image/png'
    $result.agent_input_attachment_match = $true
    $result.agent_input_result = 'accepted'
    $result.passed = $result.preview_visible -and $result.agent_decoded_png -and $inputAccepted
} catch {
    $result.passed = $false
    $result.error = $_.Exception.Message
} finally {
    if ($graphics) { $graphics.Dispose() }
    if ($bitmap) { $bitmap.Dispose() }
    if ($writer) { $writer.Dispose() }
    if ($reader) { $reader.Dispose() }
    if ($pipe) { $pipe.Dispose() }
    if ($process -and -not $process.HasExited) { $process.Kill(); $process.WaitForExit() }
    if ($process) { $null = $process.StandardError.ReadToEnd() }
    $background.Close()
    $background.Dispose()
    & $registerAgentExe $applicationData $agentId disable | Out-Null
    $agentDisabled = $LASTEXITCODE -eq 0
    if (Test-Path -LiteralPath $testRoot) { Remove-Item -LiteralPath $testRoot -Recurse -Force }
    $result.cleanup = [ordered]@{
        process_stopped = $process -and $process.HasExited
        agent_disabled = $agentDisabled
        temporary_data_removed = -not (Test-Path -LiteralPath $testRoot)
    }
    $resultName = "preview-result-${TargetDpi}dpi.json"
    $result | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $PSScriptRoot $resultName) -Encoding UTF8
}

$result | ConvertTo-Json -Depth 8 -Compress
if (-not $result.passed) { exit 1 }
