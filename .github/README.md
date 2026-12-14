# QEMU-360

QEMU with an emulated Microsoft Xbox 360: the Xenon CPU (with the VMX128
vector extension and an optional PowerPC to AArch64 recompiler), the
southbridge devices, XMA audio and the Xenos GPU (rendered through Metal
on macOS, in software elsewhere).

It runs the console's own boot chain from a dump of its NAND flash, or
homebrew such as XeLL. No Microsoft code or keys are included: you need a
NAND dump and keys from your own console.

Supported hosts:

- **macOS on Apple silicon**: the main platform, with the Metal GPU
  renderer and the `xrec` recompiler.
- **Windows on x86-64**: built with MSYS2. The GPU uses the software
  renderer and the CPU runs on TCG, so it is slower than on a Mac. See
  [contrib/windows/README.md](../contrib/windows/README.md).

## Download

Builds are published on the [Releases](https://github.com/Lunarixus/QEMU-360/releases) page.

- macOS: unzip the `macos-arm64` build and run
  `bin/qemu-system-ppc64 -M xbox360,...`. The binaries are not
  notarised; if macOS refuses to open them, run
  `xattr -dr com.apple.quarantine <folder>` once.
- Windows: unzip the `windows-x86_64` build and run
  `qemu-system-ppc64.exe -M xbox360,...`, or
  `run-xbox360.ps1 -Kernel xell.bin`.

## Usage

See [docs/system/ppc/xbox360.rst](../docs/system/ppc/xbox360.rst) for the
emulated hardware, the machine options, how to boot, how to create hard
disk and USB flash drive images (with the tools in
[contrib/xbox360](../contrib/xbox360)), the controller and keyboard
mapping, snapshots, GPU frame captures and every `X360_*` environment
switch.

## Building

On macOS:

```sh
brew install ninja pkgconf glib pixman libslirp ffmpeg
mkdir build && cd build
../configure --target-list=ppc64-softmmu --enable-cocoa
ninja qemu-system-ppc64
```

FFmpeg is optional; without it XMA audio is silent.

On Windows, run `contrib\windows\build-windows.ps1` from PowerShell; it
installs MSYS2 and the dependencies and builds everything. See
[contrib/windows/README.md](../contrib/windows/README.md).

## Releases

Releases are made by the [Build macOS arm64](workflows/build-macos.yml)
and [Build Windows x86-64](workflows/build-windows.yml) workflows: in the
Actions tab, choose one, press "Run workflow" and enter the version (for
example `v0.1.0`). It builds, bundles the libraries the binaries need, and
publishes the release with that tag, or adds its zip to the release if
the other workflow made it first. Run both with the same version to
release for both platforms. Untick "Publish a GitHub release" to only
build.

## Credits

The Xbox 360 machine was written with the help of the documentation and
source code of [Xenia](https://github.com/xenia-project/xenia),
[xenon-emu](https://github.com/xenon-emu/xenon),
[libxenon and XeLL](https://github.com/Free60Project) (Free60),
[freedreno](https://gitlab.freedesktop.org/mesa/mesa) and
[FFmpeg](https://ffmpeg.org); see the
[credits](../docs/system/ppc/xbox360.rst#credits) for what each was used
for.

QEMU itself is developed at [qemu.org](https://www.qemu.org); this fork
keeps its licence (GPL-2.0, see [COPYING](../COPYING)).
