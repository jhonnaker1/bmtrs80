# Third-Party Software

BMTRS80 incorporates software and other materials from third-party projects. Third-party components remain subject to their respective copyright and license terms.

The original copyright, license, and attribution notices supplied with these components are retained with their source where applicable. The notices and licences for code BMTRS80 adapts from other projects are in [`sdcard/licenses/`](../sdcard/licenses/), which becomes the `licenses` folder of the SD card.

## SDLTRS

BMTRS80 incorporates [SDLTRS](https://codeberg.org/JenGun/SDLTRS), the TRS-80 Model I/III/4/4P emulator by Jens Guenther, from Mark Grebe's SDL port of Tim Mann's [xtrs](https://tim-mann.org/xtrs.html), under the BSD 2-Clause licence, with xtrs's notices (Clarendon Hill Software's and Timothy P. Mann's, an MIT-style licence). [`third_party/sdltrs`](../third_party/sdltrs/) has a copy of its source and licences, so that a build needs nothing from Codeberg: SDLTRS's repository at commit `783d52e` (2026-11-23, after release 1.2.35).

BMTRS80 builds SDLTRS's sources unmodified, as its SDL 1.2 version without X, without its `main.c`, its Z80 debugger and its X11 clipboard code ([`src/port/sdltrs.mk`](../src/port/sdltrs.mk)), against an SDL 1.2 header of BMTRS80's own ([`src/port/compat/SDL.h`](../src/port/compat/SDL.h), with SDL 1.2's names and values) implemented by [`src/port/sdl_shim.c`](../src/port/sdl_shim.c). The menu's font ([`src/port/font_trs.h`](../src/port/font_trs.h)) is the Model 4's characters from SDLTRS's `trs_chars.c`.

Compiled into SDLTRS are a free Model 4P boot ROM written by Peter W. Cervasio for xtrs (an MIT-style licence), xtrs's stand-in ROM, and the Exatron Stringy Floppy's ROM, which SDLTRS's source says is believed to be in the public domain. Their notices, with SDLTRS's and xtrs's, are in [`sdcard/licenses/sdltrs.txt`](../sdcard/licenses/sdltrs.txt).

## The TRS-80's ROMs, LDOS and LS-DOS

Tandy's ROMs (Microsoft's BASIC is in them) are not included: the user supplies them (see [ROMS.txt](ROMS.txt)). BMTRS80 reads them under SDLTRS's file names or the chips' names in [MAME](https://www.mamedev.org/)'s `trs80l2`, `trs80m3`, `trs80m4` and `trs80m4p` sets; no MAME code is used.

LDOS 5.3.1 for the Model I and III (`ld1-531.zip`, `ld3-531.zip` from [Tim Mann's Misosys page](https://tim-mann.org/misosys.html)) is on the SD card, in its `disks` folder (kept in [`third_party/ldos`](../third_party/ldos/README.md); [`tools/get_ldos.sh`](../tools/get_ldos.sh) checks it): Roy Soltoff and William Schroeder each grant free permission to everyone to download, use and redistribute it, provided their notice is retained; it is in [`licenses/ldos.txt`](../sdcard/licenses/README.txt) on the card.

LS-DOS 6.3.1 for the Model 4 is not included. Roy Soltoff and William Schroeder let anyone download, use and redistribute it ([Tim Mann's Misosys page](https://tim-mann.org/misosys.html)), but its disk image also has Microsoft's Model 4 BASIC and the Model 4P's `MODELA/III` file (with Microsoft's Model III BASIC), which they don't own. The PC tests fetch it from Tim Mann's site to boot it.

## zlib

BMTRS80 uses [zlib](https://zlib.net) 1.3.1 by Jean-loup Gailly and Mark Adler, unmodified, for its screen captures (PNG files) and the release zips its updater reads, under the zlib licence. The `third_party/zlib` submodule is [its repository](https://github.com/madler/zlib) at that release; its notice is in [`sdcard/licenses/zlib.txt`](../sdcard/licenses/zlib.txt).

## BMTI994A

BMTRS80 is based on [BMTI994A](https://github.com/jhonnaker1/bmti994a), the bare metal TI-99/4A emulator for the Raspberry Pi, under the GNU General Public License version 3. Its kernel, display, sound, network, web UI, menu and test harness code is used here.

## BMAtariST

BMTI994A, and so BMTRS80, is based on [BMAtariST](https://github.com/jhonnaker1/bmatarist), the bare metal Atari ST emulator for the Raspberry Pi, under the GNU General Public License version 3. Its kernel, display, sound, network, web UI, menu and test harness code is used here.

## BMApple2

BMAtariST is based on [BMApple2](https://github.com/jhonnaker1/bmapple2), the bare metal Apple II emulator for the Raspberry Pi, under the GNU General Public License version 3. Its kernel, display, sound, network, web UI, menu and test harness code is used here.

## BMCoco

BMApple2 is based on [BMCoco](https://github.com/jhonnaker1/bmcoco), the bare metal Tandy Color Computer emulator for the Raspberry Pi, under the GNU General Public License version 3. Its kernel, display, sound, network, web UI, menu and test harness code is used here.

## BMA800XL

BMCoco is a fork of [BMA800XL](https://github.com/aminch/bma800xl), the bare metal Atari 800XL emulator for the Raspberry Pi, under the GNU General Public License version 3. Its kernel, display, sound, network and web UI code is used here, including its Raspberry Pi 4 and Pi 5 display, sound and GPU drivers, merged up to BMA800XL 1.4.7 (through BMAtariST).

## BMAmiga

BMTRS80's screen captures, profiles, updater, video mode menu and the web UI's pages for them are adapted from [BMAmiga](https://github.com/jhonnaker1/bmamiga), the bare metal Amiga emulator for the Raspberry Pi, and [BMA800XL](https://github.com/aminch/bma800xl) (the updater from [BMC64](https://github.com/randyrossi/bmc64)), under the GNU General Public License version 3.

## circle-stdlib

BMTRS80 uses the [circle-stdlib project](https://github.com/smuehlst/circle-stdlib), v21, which includes [Circle](https://github.com/rsta2/circle) by Rene Stange and the newlib C library.

See [`third_party/circle-stdlib/`](https://github.com/smuehlst/circle-stdlib/tree/v21) for the version used by BMTRS80 and its accompanying copyright and license information. newlib's notices are in [`sdcard/licenses/newlib.txt`](../sdcard/licenses/newlib.txt) and [`sdcard/licenses/libgloss.txt`](../sdcard/licenses/libgloss.txt).

The Raspberry Pi 4 and Pi 5 HDMI sound ([`src/av/hdmisound.cpp`](../src/av/hdmisound.cpp)) is adapted from Circle's HDMI sound driver, under Circle's GNU General Public License version 3 or later.

## GCC Runtime

BMTRS80 links runtime code from the [Arm GNU Toolchain](https://developer.arm.com/downloads/-/arm-gnu-toolchain-downloads) 15.2.rel1 (GCC), under the GNU General Public License version 3 with the GCC Runtime Library Exception 3.1. The toolchain's GCC licence section is in [`sdcard/licenses/GCC-Runtime.txt`](../sdcard/licenses/GCC-Runtime.txt).

## BMC64

BMTRS80 incorporates source code from the [BMC64 project](https://github.com/randyrossi/bmc64) by Randy Rossi and contributors.

See [BMC64](https://github.com/randyrossi/bmc64) for its source and its accompanying copyright and license information.

BMC64-derived files retain their original license and attribution notices: the Apache License 2.0 (see [the included license](../sdcard/licenses/Apache-2.0.txt)) or BMC64's GNU General Public License version 3. Modifications are identified in their headers.

## Raspberry Pi Firmware

BMTRS80 includes the Raspberry Pi boot firmware (`bootcode.bin`, `start.elf`, `fixup.dat`, and for the Raspberry Pi 4 `start4.elf` and `fixup4.dat`) and the Raspberry Pi 4 and Pi 5 device trees from the [Raspberry Pi firmware repository](https://github.com/raspberrypi/firmware).

Their licences are next to them, in [`sdcard/firmware/`](../sdcard/firmware/) and on the SD card: `LICENCE.broadcom` for the firmware and `COPYING.linux` for the device trees. See the [Raspberry Pi firmware repository](https://github.com/raspberrypi/firmware/tree/master/boot) for more.

## crt-pi

BMTRS80 uses the crt-pi CRT shader by davej, as included in BMC64, under the GNU General Public License version 2 or later: on the ARM, and compiled for the Raspberry Pi 4 and Pi 5's 3D GPU from [`tools/v3dshader/crt.frag`](../tools/v3dshader/crt.frag). See [`sdcard/licenses/crt-pi.txt`](../sdcard/licenses/crt-pi.txt) and [`sdcard/licenses/GPL-2.0.txt`](../sdcard/licenses/GPL-2.0.txt).

## Mesa

BMTRS80 uses the [Mesa 3D graphics library](https://mesa3d.org/)'s Broadcom V3D drivers in three ways. The adapted files, with their copyright notices, and Mesa's MIT licence are in [`sdcard/licenses/Mesa-MIT.txt`](../sdcard/licenses/Mesa-MIT.txt).

- **Adapted into the Raspberry Pi 4 and Pi 5 kernels** ([`src/v3d/`](../src/v3d/)): control list packet layouts and packing rules, the rendering job, texture and tile layouts, and the GPU's device facts. The V3D 4.2 (Pi 4) material is from Mesa 26.2.4, the V3D 7.1 (Pi 5) material from Mesa 25.2.8.
- **Adapted into the shader compiler tool** ([`tools/v3dshader/`](../tools/v3dshader/)): the shader preparation that Mesa's drivers do before compiling. The tool is built on a PC against Mesa 25.2.8 and is not part of the SD card.
- **As the shader compiler:** the compiled shaders in `src/v3d/` (`shader_*.h`, `shader71_*.h`) are output of Mesa 25.2.8's V3D compiler. Compiling with Mesa doesn't make them Mesa code: the crt-pi shaders are under crt-pi's licence (above), the others are BMTRS80's.

## Linux

For the 3D GPU of the Raspberry Pi 4 and Pi 5, BMTRS80 adapts parts of the Linux kernel's V3D driver and BCM2835 power domain driver ([`src/v3d/`](../src/v3d/)), from the [Raspberry Pi kernel](https://github.com/raspberrypi/linux/tree/rpi-6.18.y) (`rpi-6.18.y`), under the GNU General Public License version 2 or later. See [`sdcard/licenses/Linux-V3D.txt`](../sdcard/licenses/Linux-V3D.txt) and [`sdcard/licenses/GPL-2.0.txt`](../sdcard/licenses/GPL-2.0.txt).

The Raspberry Pi 4 and Pi 5 display implementation ([`src/kms/pi4/`](../src/kms/pi4/), [`src/kms/pi5/`](../src/kms/pi5/) and the HDMI sound in [`src/av/`](../src/av/)) was independently written using hardware information documented in the Linux vc4 driver (`rpi-6.18.y`). No code from that driver was copied or incorporated.

## Circle ARM stub

For the Raspberry Pi 4, BMTRS80 includes `armstub8-rpi4.bin`, built from [Circle's `boot/armstub`](https://github.com/rsta2/circle/tree/master/boot/armstub) source, under Circle's [GNU General Public License version 3](https://github.com/rsta2/circle/blob/master/COPYING).

## Wi-Fi Firmware

BMTRS80 includes the Wi-Fi firmware for the Raspberry Pi's wireless chip from the [RPi-Distro firmware-nonfree repository](https://github.com/RPi-Distro/firmware-nonfree), downloaded when BMTRS80 is built.

See the `firmware/` folder on the SD card for the Broadcom, Cypress and Synaptics licenses that accompany it.

The Pi 5's files (`brcmfmac43455-sdio.raspberrypi,5-model-b.*`) are copies of the `brcmfmac43455-sdio.*` files under the name Circle looks for on the Pi 5, under the same Cypress license.

## Other Third-Party Components

Additional third-party components and supporting materials may be present in the BMTRS80 source tree. Where such material is accompanied by its own copyright, license, or attribution notices, those notices and terms continue to apply.
