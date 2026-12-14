# Build QEMU-360 (qemu-system-ppc64 with the xbox360 machine) on Windows.
#
# Run from PowerShell in the repository root:
#   .\contrib\windows\build-windows.ps1 [-Prefix C:\qemu-360-win] [-Jobs 8]
#
# It installs MSYS2 (with winget) if it is missing, the UCRT64 toolchain and
# libraries, builds the ppc64-softmmu target and installs a self-contained
# folder (exes + DLLs + data files) at -Prefix.
param(
    [string]$Prefix = 'C:\qemu-360-win',
    [string]$Msys = 'C:\msys64',
    [int]$Jobs = [Environment]::ProcessorCount,
    [switch]$SkipDeps
)
$ErrorActionPreference = 'Stop'
$src = (Resolve-Path "$PSScriptRoot\..\..").Path

if ($src.Length -gt 40) {
    Write-Warning "The source path '$src' is long; QEMU's build can hit Windows' 260-character path limit. Clone to a short path such as C:\src\qemu-360 if the build fails."
}

$bash = Join-Path $Msys 'usr\bin\bash.exe'
function Invoke-Msys([string]$cmd) {
    $env:MSYSTEM = 'UCRT64'; $env:CHERE_INVOKING = '1'
    & $bash -lc $cmd
    if ($LASTEXITCODE -ne 0) { throw "MSYS2 command failed ($LASTEXITCODE): $cmd" }
}
function Stop-Msys {
    Get-Process | Where-Object { $_.Path -like "$Msys\*" } |
        Stop-Process -Force -ErrorAction SilentlyContinue
    Remove-Item "$Msys\var\lib\pacman\db.lck" -Force -ErrorAction SilentlyContinue
}

if (-not (Test-Path $bash)) {
    Write-Host '==> Installing MSYS2 with winget'
    winget install --id MSYS2.MSYS2 -e --accept-source-agreements --accept-package-agreements --disable-interactivity
    if (-not (Test-Path $bash)) { throw "MSYS2 not found at $Msys after install" }
}

if (-not $SkipDeps) {
    Write-Host '==> Updating MSYS2 (core, then the rest)'
    # The first update replaces pacman/msys-runtime and asks to close all
    # MSYS2 processes; --noconfirm does not answer that prompt.
    Stop-Msys; 'y' | & $bash -lc 'pacman -Syu --noconfirm'
    Stop-Msys; 'y' | & $bash -lc 'pacman -Syu --noconfirm'
    Stop-Msys

    Write-Host '==> Installing build dependencies'
    $pkgs = @(
        'git', 'make', 'diffutils', 'bison', 'flex',
        'mingw-w64-ucrt-x86_64-toolchain', 'mingw-w64-ucrt-x86_64-python',
        'mingw-w64-ucrt-x86_64-python-distlib', 'mingw-w64-ucrt-x86_64-meson',
        'mingw-w64-ucrt-x86_64-ninja', 'mingw-w64-ucrt-x86_64-pkgconf',
        'mingw-w64-ucrt-x86_64-glib2', 'mingw-w64-ucrt-x86_64-pixman',
        'mingw-w64-ucrt-x86_64-SDL2', 'mingw-w64-ucrt-x86_64-gtk3',
        'mingw-w64-ucrt-x86_64-libslirp', 'mingw-w64-ucrt-x86_64-zstd',
        'mingw-w64-ucrt-x86_64-dtc', 'mingw-w64-ucrt-x86_64-ffmpeg'
    ) -join ' '
    Invoke-Msys "pacman -S --noconfirm --needed $pkgs"
}

$srcU = '/' + ($src -replace '^([A-Za-z]):', '$1').Replace('\', '/')
$prefixU = '/' + ($Prefix -replace '^([A-Za-z]):', '$1').Replace('\', '/')

Write-Host '==> Configuring'
Invoke-Msys "cd '$srcU' && git config core.longpaths true; mkdir -p build && cd build && ../configure --target-list=ppc64-softmmu --prefix='$prefixU' --enable-sdl --enable-gtk --enable-slirp --disable-werror --disable-docs"

Write-Host "==> Building ($Jobs jobs)"
Invoke-Msys "cd '$srcU/build' && ninja -j $Jobs"

Write-Host "==> Installing to $Prefix"
Invoke-Msys "cd '$srcU/build' && ninja install"

Write-Host '==> Bundling DLLs'
# Every UCRT64 DLL the exes link against, plus SDL3.dll: MSYS2's SDL2.dll
# is sdl2-compat, which loads SDL3.dll at run time ("Failed loading SDL3
# library" otherwise).
Invoke-Msys "cd '$prefixU' && for f in *.exe; do ldd `"`$f`"; done | grep -i ucrt64 | awk '{print `$3}' | sort -u | xargs -I{} cp -u {} . && cp -u /ucrt64/bin/SDL3.dll ."
Copy-Item "$PSScriptRoot\run-xbox360.ps1" $Prefix -Force

$exe = Join-Path $Prefix 'qemu-system-ppc64.exe'
$env:PATH = "$env:SystemRoot\System32;$env:SystemRoot"
& $exe --version
& $exe -machine help | Select-String 'xbox360'
Write-Host "`nDone. Run: $Prefix\run-xbox360.ps1 -Kernel xell.bin   (see contrib\windows\README.md)"
