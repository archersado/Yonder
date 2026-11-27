# CU-S6 Windows 开发机运行时来源与签名状态的只读诊断；不构建或签署分发包。
$ErrorActionPreference = 'Stop'

function Signature-Status([string]$path) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return 'missing' }
    try { return [string](Get-AuthenticodeSignature -FilePath $path).Status }
    catch { return 'unreadable' }
}

try {
    $stage = 'resolve_root'
    $root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
    $cua = Join-Path $root 'apps\desktop\cua'
    $stage = 'read_manifests'
    $manifest = Get-Content -LiteralPath (Join-Path $cua 'package.json') -Raw | ConvertFrom-Json
    Add-Type -AssemblyName System.Web.Extensions
    $serializer = New-Object System.Web.Script.Serialization.JavaScriptSerializer
    $serializer.MaxJsonLength = 10485760
    $lock = $serializer.DeserializeObject((Get-Content -LiteralPath (Join-Path $cua 'package-lock.json') -Raw))
    $stage = 'read_lock_entries'
    $driverKey = 'node_modules/@trycua/cua-driver'
    $nativeKey = 'node_modules/@trycua/cua-driver-win32-x64-msvc'
    $driverLock = $lock['packages'][$driverKey]
    $nativeLock = $lock['packages'][$nativeKey]
    $driverDir = Join-Path $cua 'node_modules\@trycua\cua-driver'
    $nativeDir = Join-Path $cua 'node_modules\@trycua\cua-driver-win32-x64-msvc'
    $stage = 'read_installed_packages'
    $driverInstalled = Get-Content -LiteralPath (Join-Path $driverDir 'package.json') -Raw | ConvertFrom-Json
    $nativeInstalled = Get-Content -LiteralPath (Join-Path $nativeDir 'package.json') -Raw | ConvertFrom-Json
    $node = Join-Path $env:LOCALAPPDATA 'Yonder\Toolchains\node-v24.22.1-win-x64\node.exe'
    $stage = 'read_node_version'
    $nodePresent = Test-Path -LiteralPath $node -PathType Leaf
    $nodeVersion = if ($nodePresent) { [string](& $node --version) } else { 'missing' }
    $sdkDll = Join-Path $nativeDir 'cua_driver_sdk.dll'
    $nativeModule = Join-Path $nativeDir 'cua_driver_node_runtime.node'
    $stage = 'compare_versions'
    $versionMatched = $manifest.dependencies.'@trycua/cua-driver' -eq '0.25.0' -and
        $driverLock['version'] -eq '0.25.0' -and $nativeLock['version'] -eq '0.25.0' -and
        $driverInstalled.version -eq '0.25.0' -and $nativeInstalled.version -eq '0.25.0'
    $stage = 'read_signatures'
    [pscustomobject]@{
        schema_version = 'yonder-windows-cua-package-provenance-probe/v1'
        platform = 'windows'
        probe_ready = $true
        versions_match_locked_sdk = [bool]$versionMatched
        driver_lock_integrity_present = [bool]([string]$driverLock['integrity'] -match '^sha512-')
        native_lock_integrity_present = [bool]([string]$nativeLock['integrity'] -match '^sha512-')
        node_version = $nodeVersion
        node_signature_status = Signature-Status $node
        sdk_dll_signature_status = Signature-Status $sdkDll
        native_module_signature_status = Signature-Status $nativeModule
        worker_source_present = [bool](Test-Path -LiteralPath (Join-Path $root 'crates\adapters\src\cua_worker.mjs') -PathType Leaf)
        windows_product_bundle_verified = $false
        yonder_signing_identity_verified = $false
        distribution_ready = $false
        admission_ready = $false
    } | ConvertTo-Json -Compress
} catch {
    [pscustomobject]@{
        schema_version = 'yonder-windows-cua-package-provenance-probe/v1'
        platform = 'windows'
        probe_ready = $false
        reason = 'probe_error'
        error_stage = $stage
        distribution_ready = $false
        admission_ready = $false
    } | ConvertTo-Json -Compress
    exit 1
}
