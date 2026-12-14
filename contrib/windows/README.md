# QEMU-360 on Windows

This branch builds the `xbox360` machine (`qemu-system-ppc64`) on Windows
(x86-64) with MSYS2's UCRT64 toolchain. Upstream only targets macOS on Apple
silicon. This branch adds a few small portability fixes and these scripts.

## Build

In PowerShell:

```powershell
git clone -b windows https://github.com/<you>/QEMU-360 C:\src\qemu-360
cd C:\src\qemu-360
.\contrib\windows\build-windows.ps1
```

Clone to a short path. QEMU's source tree hits Windows' 260-character path
limit under deep folders such as `AppData`. You need about 6 GB free: about
3 GB for MSYS2 and about 2 GB for the build.

The script installs MSYS2 to `C:\msys64` with winget if it isn't there. It
then installs the dependencies, builds, and installs a self-contained folder
at `C:\qemu-360-win`, with the exes, DLLs and firmware data. Use `-Prefix` to
put that folder somewhere else. Use `-SkipDeps` to rebuild without touching
MSYS2.

If PowerShell refuses to run the script, allow local scripts for this
session first:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
```

## Run

```powershell
# Homebrew (XeLL)
C:\qemu-360-win\run-xbox360.ps1 -Kernel C:\path\to\xell.bin

# Your own console's NAND
C:\qemu-360-win\run-xbox360.ps1 -Nand nand.bin -OneblKey <hex> -CpuKey <hex> -Hdd hdd.img -Net

# Hard disk image
C:\qemu-360-win\qemu-img.exe create -f raw hdd.img 20G
```

Any extra arguments go straight to QEMU. Machine options and environment
variables are documented in `docs/system/ppc/xbox360.rst`.

## Windows limitations

- **Graphics:** the GPU uses the software renderer. The fast renderer
  (Metal) is macOS only. `X360_GPU_THREADS` sets the renderer's worker
  threads.
- **CPU translation:** the `xrec` recompiler emits AArch64 code, so on an
  x86-64 PC the guest CPU runs on TCG.
- **Controller:** the emulated pad takes keyboard input only. Host gamepad
  input uses macOS's GameController framework.

## Changes from upstream

- `hw/ppc/xenos_metal.h`, `hw/ppc/xenos_gpu.c`: the X360_CTL switch
  variables now exist without Metal.
- `hw/ppc/xenos_gpu.c`: `g_get_num_processors()` instead of `sysconf()`.
- `target/ppc/xrec.c`: `VirtualAlloc`/`memset` instead of `mmap`, and
  `CaptureStackBackTrace` instead of `backtrace()`.
- `scripts/symlink-install-tree.py`: without symlink rights (Developer Mode
  off), it skips the `qemu-bundle` tree instead of failing configure. Run
  from the installed folder instead.
