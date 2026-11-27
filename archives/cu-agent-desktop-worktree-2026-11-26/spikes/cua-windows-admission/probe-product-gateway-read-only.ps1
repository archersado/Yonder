param([Parameter(Mandatory = $true)][ValidatePattern('^[A-Za-z0-9_-]{1,128}$')][string]$AgentId)
# CU-S6 仅以已登记的本地 Agent 身份向 Windows 产品 Gateway 发送 hello。
$ErrorActionPreference = 'Stop'
$pipe = $null
$writer = $null
$reader = $null
$stage = 'connect'
try {
    $pipe = New-Object System.IO.Pipes.NamedPipeClientStream('.', 'com.yonder.desktop.agent', [System.IO.Pipes.PipeDirection]::InOut)
    $pipe.Connect(3000)
    $stage = 'streams'
    $encoding = New-Object System.Text.UTF8Encoding($false)
    $writer = New-Object System.IO.StreamWriter($pipe, $encoding, 4096, $true)
    $writer.AutoFlush = $true
    $reader = New-Object System.IO.StreamReader($pipe, $encoding, $false, 4096, $true)
    $deadline = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() + 60000
    $hello = @{
        jsonrpc = '2.0'
        id = 'cu-s6-read-only-hello'
        method = 'gateway.hello'
        params = @{
            agent_id = $AgentId
            capability = 'task.read'
            deadline = $deadline
            protocol_version = @{ major = 1; minor = 18 }
        }
    }
    $writer.WriteLine(($hello | ConvertTo-Json -Compress -Depth 5))
    $stage = 'reply'
    $replyTask = $reader.ReadLineAsync()
    if (-not $replyTask.Wait(5000)) { throw 'reply_timeout' }
    $line = $replyTask.Result
    if ([string]::IsNullOrWhiteSpace($line)) { throw 'empty_reply' }
    $reply = $line | ConvertFrom-Json
    $stage = 'capabilities'
    $helloOk = $reply.id -eq 'cu-s6-read-only-hello' -and $null -eq $reply.error
    $capabilities = @($reply.result.capabilities)
    $computer = @($capabilities | Where-Object { $_.name -eq 'computer.execute' })
    $taskRead = @($capabilities | Where-Object { $_.name -eq 'task.read' })
    [pscustomobject]@{
        schema_version = 'yonder-windows-cua-product-gateway-read-only/v1'
        platform = 'windows'
        probe_ready = $true
        gateway_hello_ok = [bool]$helloOk
        gateway_error_code = if ($null -ne $reply.error) { [int]$reply.error.code } else { 0 }
        reply_kind = [string]$reply.result.kind
        task_read_available = [bool]($taskRead.Count -eq 1 -and $taskRead[0].availability -eq 'available')
        computer_execute_advertised = [bool]($computer.Count -eq 1)
        computer_execute_availability = if ($computer.Count -eq 1) { [string]$computer[0].availability } else { 'absent' }
        computer_execute_disabled = [bool]($computer.Count -eq 1 -and $computer[0].availability -eq 'dependency_missing')
        admission_ready = $false
    } | ConvertTo-Json -Compress
} catch {
    [pscustomobject]@{
        schema_version = 'yonder-windows-cua-product-gateway-read-only/v1'
        platform = 'windows'
        probe_ready = $false
        reason = 'probe_error'
        error_stage = $stage
        error_kind = $_.Exception.GetType().Name
        admission_ready = $false
    } | ConvertTo-Json -Compress
    exit 1
} finally {
    if ($null -ne $reader) { $reader.Dispose() }
    if ($null -ne $writer) { $writer.Dispose() }
    if ($null -ne $pipe) { $pipe.Dispose() }
}
if (-not ($helloOk -and $taskRead.Count -eq 1 -and $taskRead[0].availability -eq 'available' -and $computer.Count -eq 1 -and $computer[0].availability -eq 'dependency_missing')) { exit 2 }
