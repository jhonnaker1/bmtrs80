# Installation

## What you need

- A Raspberry Pi: a Pi 5, Pi 500 or Pi 500+, a Pi 4 Model B or Pi 400, a
  Pi 3 Model B, B+ or A+, a Pi Zero 2 W, a Pi 2 Model B, or a Pi Zero or
  Zero W (how fast each runs it hasn't been measured yet; see the User
  Guide)
- A microSD card (BMTRS80 itself needs only a few MB; disk images are
  tiny)
- An HDMI display, ideally one that accepts 720p at 60 Hz
- A USB keyboard; a USB gamepad if you like
- Your TRS-80 ROMs, or LS-DOS 6.3.1 for the Model 4P (see below)

## Prepare the SD card

1. Download `bmtrs80-v<version>.zip` from the releases page, or build it
   yourself (see [BUILDING.md](BUILDING.md)) and use `build/sdcard/`.
2. Format the SD card as FAT32.
3. Extract the zip to the root of the card, so that the kernels
   (`kernel_2712.img`, `kernel8-rpi4.img`, `kernel8-32.img`, `kernel7.img`,
   `kernel.img`) and `config.txt` are at the top level, not in a folder (a
   Pi 4 or 5 with them in a folder shows its firmware's "not found" screen).
4. Copy your ROMs into the `roms` folder, or LS-DOS into `disks` (below),
   and your disk images into `disks`.
5. Put the card in the Pi, connect the display and keyboard, and switch on.

There is no image to write and nothing to install on the card beyond
copying the files.

## The ROMs

The Model I, III and 4 start from Tandy's ROMs, which are copyrighted, so
BMTRS80 can't include them. Copy yours into the `roms` folder: SDLTRS's
`level2.rom` and `model3.rom`, or MAME's `trs80l2` and `trs80m3` sets,
unzipped. See [ROMS.txt](ROMS.txt).

The Model 4P needs no ROM. Get LS-DOS 6.3.1 for the Model 4 from [Tim
Mann's site](https://tim-mann.org/misosys.html) (the Model 4 disk image,
`ld4-631.zip`) and put `ld4-631.dsk` in the `disks` folder.

## First boot

The first time, BMTRS80 is a Model I if `level2.rom` is there, starting
LDOS 5.3.1 from the card. Otherwise it is a Model 4P starting LS-DOS from
`disks/ld4-631.dsk` (type a date before 2012). Each model starts its own
DOS (see the User Guide's *Disk operating systems*). Press
**F12** for the menu: *Machine* changes the model, *Disks* puts disks in
the drives, and *Machine*, *Keep These Settings* keeps them for next time.

USB keyboards and gamepads can be plugged in and out while it runs.

The display is set to 720p at 60 Hz. If you get no picture, see
[Troubleshooting](USER_GUIDE.md#troubleshooting) in the User Guide.

## Networking (optional)

To manage the card's files from a browser (and copy the ROMs to it), and
start disks and programs from it,
turn on Ethernet or Wi-Fi under *Network* in the F12 menu, then reboot; the
web UI's address is shown at the bottom of the screen. For Wi-Fi, *Scan
for Wi-Fi Networks* lists the networks in range and asks for the password.
See [Networking and the web UI](USER_GUIDE.md#networking-and-the-web-ui).

## Upgrading

A BMTRS80 with the updater (0.2.0 or later) installs a release zip itself,
from the web UI's Update page or copied to the card as
`bmtrs80-update.zip`. It asks before it replaces anything, keeps the files
you changed and backs up the rest: see [UPDATER.md](UPDATER.md).

By hand, or from 0.1.0: copy the new release's files over the old ones,
except for files you have changed: `config.txt` and `cmdline.txt` if you
edited them, and `ld1-531.dsk` and `ld3-531.dsk` in `disks` (LDOS) if you
saved anything on them. Your settings
(`bmtrs80.cfg`, `bmtrs80.t8c`, `wpa_supplicant.conf`), your profiles, ROMs, disk
images and saved states are not in the release zip and stay as they are.

With networking on, a new kernel (`kernel_2712.img` for a Pi 5, 500 or
500+, `kernel8-rpi4.img` for a Pi 4 or 400, `kernel8-32.img` for a Pi 3 or
Zero 2 W, `kernel7.img` for a Pi 2, `kernel.img` for a Pi Zero or Zero W)
can also be uploaded in the web UI's file manager and started with
**Reboot**. Updates that change other files (the Pi firmware in the root or
in `firmware/`) need the card in a computer.
