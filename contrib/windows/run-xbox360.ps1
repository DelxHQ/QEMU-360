# QEMU-360 launcher for Windows.
#   .\run-xbox360.ps1 -Kernel xell.bin
#   .\run-xbox360.ps1 -Nand nand.bin -OneblKey <hex> -CpuKey <hex> [-Hdd hdd.img] [-Net]
param(
    [string]$Nand, [string]$Kernel, [string]$OneblKey, [string]$CpuKey,
    [string]$DvdKey, [string]$Hdd, [string]$Dvd, [string]$Usb, [switch]$Net,
    [Parameter(ValueFromRemainingArguments)] $Extra
)
$m = 'xbox360'
if ($Nand)     { $m += ",nand=$Nand" }
if ($OneblKey) { $m += ",onebl-key=$OneblKey" }
if ($CpuKey)   { $m += ",cpu-key=$CpuKey" }
if ($DvdKey)   { $m += ",dvd-key=$DvdKey" }
$a = @('-M', $m, '-display', 'sdl', '-serial', 'stdio')
if ($Kernel) { $a += @('-kernel', $Kernel) }
if ($Hdd) { $a += @('-drive', "if=none,id=x360hdd,file=$Hdd,format=raw") }
if ($Dvd) { $a += @('-drive', "if=none,id=x360dvd,file=$Dvd,format=raw,media=cdrom,readonly=on") }
if ($Usb) { $a += @('-drive', "if=none,id=x360usb,file=$Usb,format=raw") }
if ($Net) { $a += @('-netdev', 'user,id=n0', '-net', 'nic,netdev=n0,model=xbox360-enet') }
if ($Extra) { $a += $Extra }
& "$PSScriptRoot\qemu-system-ppc64.exe" @a
