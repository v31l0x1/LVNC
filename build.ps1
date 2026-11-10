$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

if (-not $env:VCPKG_ROOT) {
    if (Test-Path "C:\vcpkg\vcpkg.exe") {
        $env:VCPKG_ROOT = "C:\vcpkg"
    } else {
        throw "Set VCPKG_ROOT to a vcpkg installation with libyuv, libvpx, aom and opus for x64-windows-static."
    }
}

if (-not $env:LIBCLANG_PATH) {
    $llvm = Join-Path $PSScriptRoot "..\.tools\llvm\clang+llvm-18.1.8-x86_64-pc-windows-msvc\bin"
    if (Test-Path (Join-Path $llvm "libclang.dll")) {
        $env:LIBCLANG_PATH = $llvm
    } else {
        throw "Set LIBCLANG_PATH to a directory containing libclang.dll."
    }
}

$sciter = Join-Path $PSScriptRoot "res\sciter.dll"
if (-not (Test-Path $sciter)) {
    throw "res\sciter.dll is required; it is embedded into the executable."
}

python res/inline-sciter.py
if ($LASTEXITCODE -ne 0) {
    throw "UI generation failed"
}

# Cargo writes progress and warnings to stderr; Windows PowerShell turns that into a
# terminating NativeCommandError under ErrorActionPreference=Stop, so check the exit code.
$ErrorActionPreference = "Continue"
cargo build --release --features inline --bin lvnc
$code = $LASTEXITCODE
$ErrorActionPreference = "Stop"
if ($code -ne 0) {
    throw "cargo build failed with exit code $code"
}

$out = Join-Path $PSScriptRoot "target\release"
$stale = @(
    "sciter.dll", "sciter-temp.dll", "librustdesk.dll",
    "librustdesk.dll.exp", "librustdesk.dll.lib", "librustdesk.lib",
    "librustdesk.pdb",
    "rustdesk.exe", "rustdesk.pdb", "rustdesk.zip", "Rdesk.zip", "rustdesk.d",
    "naming.exe", "naming.pdb", "naming.d",
    "service.exe", "service.pdb", "service.d"
)
foreach ($name in $stale) {
    Remove-Item (Join-Path $out $name) -Force -ErrorAction SilentlyContinue
}
foreach ($name in @("Rdesk", "temp-sciter", "sciter-js-sdk-main")) {
    Remove-Item (Join-Path $out $name) -Recurse -Force -ErrorAction SilentlyContinue
}
$deps = Join-Path $out "deps"
foreach ($name in @(
    "librustdesk.dll", "librustdesk.lib", "librustdesk.pdb",
    "rustdesk.exe", "rustdesk.pdb", "naming.exe", "naming.pdb",
    "service.exe", "service.pdb"
)) {
    Remove-Item (Join-Path $deps $name) -Force -ErrorAction SilentlyContinue
}

Write-Host "Built $out\lvnc.exe"
