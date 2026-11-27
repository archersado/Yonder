# CU-S6 临时目录组装并只读加载 Windows Node/trycua；不构建产品分发包。
$ErrorActionPreference = 'Stop'
$stage = 'init'
$temporary = $null
$result = @{
    schema_version = 'yonder-windows-cua-portable-runtime-probe/v2'
    platform = 'windows'
    probe_ready = $false
    files_match_source = $false
    sdk_module_loaded = $false
    metadata_ok = $false
    worker_rejected_unknown_tool = $false
    worker_exited = $false
    worker_observation_files_absent = $false
    cleanup_succeeded = $false
    windows_product_bundle_verified = $false
    distribution_ready = $false
    admission_ready = $false
}

try {
    $stage = 'resolve_sources'
    $root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
    $cua = Join-Path $root 'apps\desktop\cua'
    $sourceNode = Join-Path $env:LOCALAPPDATA 'Yonder\Toolchains\node-v24.22.1-win-x64\node.exe'
    if (-not (Test-Path -LiteralPath $sourceNode -PathType Leaf)) { throw 'node_missing' }
    $temporary = Join-Path $env:TEMP ('yonder-cua-spike-' + [guid]::NewGuid().ToString('N'))
    $runtime = New-Item -ItemType Directory -Path $temporary -ErrorAction Stop
    $stage = 'copy_runtime'
    $copiedNode = Join-Path $runtime.FullName 'node.exe'
    Copy-Item -LiteralPath $sourceNode -Destination $copiedNode
    Copy-Item -LiteralPath (Join-Path $root 'crates\adapters\src\cua_worker.mjs') -Destination (Join-Path $runtime.FullName 'cua_worker.mjs')
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'portable-runtime-read.mjs') -Destination (Join-Path $runtime.FullName 'portable-runtime-read.mjs')
    foreach ($scope in @('@trycua', '@ubjs')) {
        New-Item -ItemType Directory -Path (Join-Path $runtime.FullName ('node_modules\' + $scope)) | Out-Null
    }
    foreach ($package in @('@trycua\cua-driver', '@trycua\cua-driver-win32-x64-msvc', '@ubjs\core', '@ubjs\node', '@ubjs\node-win32-x64-msvc')) {
        $parts = $package.Split('\')
        Copy-Item -LiteralPath (Join-Path $cua ('node_modules\' + $package)) -Destination (Join-Path $runtime.FullName ('node_modules\' + $parts[0])) -Recurse
    }
    $sdk = Join-Path $runtime.FullName 'node_modules\@trycua\cua-driver\dist\index.js'
    $nativeSource = Join-Path $cua 'node_modules\@trycua\cua-driver-win32-x64-msvc'
    $nativeCopy = Join-Path $runtime.FullName 'node_modules\@trycua\cua-driver-win32-x64-msvc'
    $checks = @(
        @($sourceNode, $copiedNode),
        @((Join-Path $root 'crates\adapters\src\cua_worker.mjs'), (Join-Path $runtime.FullName 'cua_worker.mjs')),
        @((Join-Path $nativeSource 'cua_driver_sdk.dll'), (Join-Path $nativeCopy 'cua_driver_sdk.dll')),
        @((Join-Path $nativeSource 'cua_driver_node_runtime.node'), (Join-Path $nativeCopy 'cua_driver_node_runtime.node'))
    )
    $stage = 'compare_copies'
    $result.files_match_source = [bool](-not @($checks | Where-Object { (Get-FileHash -LiteralPath $_[0] -Algorithm SHA256).Hash -ne (Get-FileHash -LiteralPath $_[1] -Algorithm SHA256).Hash }).Count)
    $stage = 'load_sdk'
    $replyText = & $copiedNode (Join-Path $runtime.FullName 'portable-runtime-read.mjs') $sdk
    if ($LASTEXITCODE -ne 0) { throw 'node_failed' }
    $reply = $replyText | ConvertFrom-Json
    if ($reply.schema_version -ne 'yonder-windows-cua-portable-runtime-read/v1') { throw 'reply_invalid' }
    $result.sdk_module_loaded = [bool]$reply.sdk_module_loaded
    $result.metadata_ok = [bool]$reply.metadata_ok
    $stage = 'worker_reject_unknown_tool'
    $observations = New-Item -ItemType Directory -Path (Join-Path $runtime.FullName 'observations')
    $start = New-Object System.Diagnostics.ProcessStartInfo
    $start.FileName = $copiedNode
    $start.Arguments = ('"{0}" "{1}" "{2}"' -f (Join-Path $runtime.FullName 'cua_worker.mjs'), $sdk, $observations.FullName)
    $start.UseShellExecute = $false
    $start.RedirectStandardInput = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.CreateNoWindow = $true
    $child = New-Object System.Diagnostics.Process
    $child.StartInfo = $start
    try {
        if (-not $child.Start()) { throw 'worker_start_failed' }
        $child.StandardInput.WriteLine((@{
            task_id = 'portable-probe'
            step_id = 'reject'
            attempt_id = 'one'
            worker_instance_id = 'isolated'
            host_session_id = 'diagnostic'
            tool_name = '__yonder_probe_unsupported__'
            arguments = @{}
        } | ConvertTo-Json -Compress))
        $child.StandardInput.Close()
        if (-not $child.WaitForExit(10000)) { throw 'worker_timeout' }
        $result.worker_exited = $child.ExitCode -eq 0
        $workerReply = $child.StandardOutput.ReadToEnd() | ConvertFrom-Json
        $result.worker_rejected_unknown_tool = [bool](
            $workerReply.tool_name -eq $null -and
            $workerReply.action_known -eq $false -and
            $workerReply.action_succeeded -eq $false -and
            $workerReply.observe_valid -eq $false -and
            $workerReply.failure_stage -eq 'metadata' -and
            $null -eq $workerReply.screenshot_path
        )
        $result.worker_observation_files_absent = [bool](-not @(Get-ChildItem -LiteralPath $observations.FullName -File).Count)
    } finally {
        if (-not $child.HasExited) { $child.Kill(); $child.WaitForExit() }
        $child.Dispose()
    }
    $result.probe_ready = $true
} catch {
    $result.error_stage = $stage
} finally {
    if ($null -ne $temporary -and (Test-Path -LiteralPath $temporary)) {
        try {
            Remove-Item -LiteralPath $temporary -Recurse -Force -ErrorAction Stop
            $result.cleanup_succeeded = $true
        } catch { $result.cleanup_succeeded = $false }
    }
    $result | ConvertTo-Json -Compress
}
if (-not ($result.probe_ready -and $result.files_match_source -and $result.sdk_module_loaded -and $result.metadata_ok -and $result.worker_rejected_unknown_tool -and $result.worker_exited -and $result.worker_observation_files_absent -and $result.cleanup_succeeded)) { exit 1 }
