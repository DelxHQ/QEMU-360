# Handoff: QEMU-360 on Windows

For the Claude agent picking this up on the user's home Windows PC.

## Goal

Get QEMU-360 (the `xbox360` machine in `qemu-system-ppc64`) building and
running on the user's home Windows PC. Upstream is
https://github.com/Lunarixus/QEMU-360 (default branch `xbox360`), which only
supports macOS on Apple silicon. This fork's `windows` branch adds the
Windows port.

## State as of 2026-12-14

Done and verified on a Windows 11 x86-64 machine (12 cores):

- The `windows` branch is one commit on top of upstream `xbox360`
  (f3ec4337f7). It has 4 portability fixes and `contrib/windows/`. See
  `contrib/windows/README.md` under "Changes from upstream".
- `contrib/windows/build-windows.ps1` builds from scratch: it installs MSYS2
  if missing, installs the UCRT64 dependencies, configures `ppc64-softmmu`,
  builds, installs to `C:\qemu-360-win`, and bundles DLLs. It was run and
  checked with `-SkipDeps` against an existing build tree. The full
  from-scratch path (MSYS2 install and updates) was done by hand with the
  same commands, but not as one run of the script.
- Runtime check: `-M xbox360 -kernel <4-byte "b ." loop>` booted. All 6
  Xenon threads came up, thread 0 ran at `0x1c000000`, the rest sat at the
  reset vector, and the SDL window opened. `-M xbox360,help` lists the
  machine options.
- Not tested: XeLL, or a real NAND boot with keys. No Microsoft code or
  keys were used, and none should be added to this repo.

## Steps on the home PC

```powershell
git clone -b windows https://github.com/p3n1cillin/QEMU-360 C:\src\qemu-360
cd C:\src\qemu-360
powershell -ExecutionPolicy Bypass -File .\contrib\windows\build-windows.ps1
C:\qemu-360-win\run-xbox360.ps1 -Kernel C:\path\to\xell.bin
```

The user supplies their own XeLL build and/or NAND dump and keys. Machine
options are in `docs/system/ppc/xbox360.rst`.

## Pitfalls already hit (and handled)

1. **Path too long.** Cloning under a deep folder such as AppData fails
   with "Filename too long". Clone to `C:\src\qemu-360` and set
   `git config core.longpaths true` (the script does this).
2. **MSYS2's first `pacman -Syu` blocks** on "close all MSYS2 processes
   [Y/n]" even with `--noconfirm`. The script pipes `y` in, kills leftover
   MSYS2 processes and deletes `C:\msys64\var\lib\pacman\db.lck`. The lock
   file can be read-only, so `Remove-Item` needs `-Force`.
3. **Configure fails in `symlink-install-tree.py`.** Symlinks need Developer
   Mode. The patched script skips the `qemu-bundle` tree, so run QEMU from
   the installed prefix, not from `build\`.
4. **"Failed loading SDL3 library" popup.** MSYS2's `SDL2.dll` is
   sdl2-compat and loads `SDL3.dll` at run time, so `ldd` doesn't list it.
   The script copies `SDL3.dll` into the prefix explicitly.
5. **Calling MSYS2 bash from PowerShell.** Use single-quoted command
   strings, or escape `$` with a backtick. In double quotes, PowerShell
   eats `$f`, `$3` and so on.
6. **CRLF.** The checked-out sources have CRLF line endings. When patching
   with scripts, keep the file's existing line endings.

## Known limitations (expected, not bugs)

- The GPU uses the software renderer. The fast renderer
  (`xenos_metal.m`) is Metal/macOS only and is excluded from the build on
  Windows.
- The `xrec` recompiler is AArch64 only. On x86-64 it is compiled but
  never used, and the guest runs on TCG.
- Host gamepads: XInput only (`hw/usb/x360pad-host-win32.c`, added after
  the first Windows commit and not yet tested on hardware).
  DirectInput-only pads are not read.

## Possible next steps, if the user asks

- Boot XeLL (`-serial stdio` shows its output) and then a real NAND, and
  fix any Windows-specific runtime problems. Device logs are enabled with
  env vars such as `X360_SMCLOG=1`; the full list is in the docs.
- Measure software-renderer speed and tune `X360_GPU_THREADS`.
- Measure the vCPU idle sleep on Windows: `HELPER(xenon_pause)` in
  `target/ppc/misc_helper.c` sleeps in 10 us `nanosleep` slices, which
  Windows can't do (it rounds to 0 or about 1 ms). `WaitOnAddress` would
  be the counterpart of the macOS path in `include/qemu/idle-wait.h`.
- Non-XInput gamepads (DualShock/DualSense) through SDL's gamepad API.
- A Direct3D/Vulkan renderer to replace Metal. This is a big job.
- Pull in upstream changes:
  `git remote add upstream https://github.com/Lunarixus/QEMU-360`, then
  `git fetch upstream` and `git rebase upstream/xbox360`.
