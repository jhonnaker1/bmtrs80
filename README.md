# BMTRS80

BMTRS80 is a bare metal TRS-80 emulator for the Raspberry Pi. It runs
[SDLTRS](https://codeberg.org/JenGun/SDLTRS), Jens Guenther's and Mark
Grebe's SDL port of Tim Mann's [xtrs](https://tim-mann.org/xtrs.html),
directly on the hardware, with no Linux underneath, the same way
[BMC64](https://github.com/randyrossi/bmc64) does for the Commodore 64,
[BMA800XL](https://github.com/aminch/bma800xl) for the Atari 800XL,
[BMCoco](https://github.com/jhonnaker1/bmcoco) for the Tandy Color Computer,
[BMApple2](https://github.com/jhonnaker1/bmapple2) for the Apple II,
[BMAtariST](https://github.com/jhonnaker1/bmatarist) for the Atari ST and
[BMTI994A](https://github.com/jhonnaker1/bmti994a) for the TI-99/4A.

BMTRS80 is based on BMTI994A, which is based on BMAtariST, BMApple2 and
BMCoco, which is based on [BMA800XL](https://github.com/aminch/bma800xl)
by Adam Minchinton, which is based on
[BMC64](https://github.com/randyrossi/bmc64) by Randy Rossi. The emulator is
replaced by SDLTRS; the kernel, display, sound, network and web UI come
from those projects.

BMTRS80 wouldn't be possible without the work behind the open source
projects it builds on. Thanks to their authors and contributors for making
it available; see the [third-party](docs/THIRD_PARTY.md) acknowledgements.

- Emulates the TRS-80 **Model I, Model III, Model 4 and Model 4P**, and
  SDLTRS's clones (the EACA Video Genie and Genie III, the LNW80, the
  Prologica CP-500 and others), with SDLTRS's Z80, its video (64x16 and
  80x24 text, and its hi-res graphics boards), floppy disk controllers,
  hard disks, cassette and sound
- Floppy disks in drives :0 to :3 (JV1, JV3 and DMK images), written as the
  TRS-80 writes; hard disks, cassettes (`.cas`, `.cpt`, `.wav`) and
  programs (`.cmd`, loaded and run)
- The Model 4P needs no Tandy ROM: SDLTRS's free boot ROM (Peter
  Cervasio's, from xtrs) starts LS-DOS 6.3.1 from a disk
- Disks and programs on the SD card or on up to three USB sticks (FAT32 or exFAT)
- USB keyboards with the TRS-80's keys where an American keyboard has them;
  USB gamepads or joysticks wired to the GPIO header as the TRS-80's
  joystick; USB mice for programs that use SDLTRS's mouse driver
- Saved states: ten slots, the whole machine
- Profiles: a TRS-80 for each model, or for each use, with its own disks and
  settings
- Screen captures (Shift+F12), as PNG files on the card
- No shutdown needed: just switch it off
- A menu (F12) in the Model 4's characters on a green screen: disks,
  programs and cassettes, saved states, the model, the joystick, the
  monitor's colour, video, sound and network; and SDLTRS's own menu (F7)
  for everything else
- Optional Ethernet or Wi-Fi with BMC64's web UI: manage the SD card from a
  browser, start disks and programs, and change disks while the TRS-80 runs
- Updates itself from a release zip, keeping your files

## The TRS-80's ROMs

The Model I, III and 4 start from Tandy's ROMs, which are copyrighted and
not included. Copy your own into the card's `roms` folder: `level2.rom`
(the Model I) and `model3.rom` (the Model III and 4), or MAME's
`trs80l2` and `trs80m3` sets unzipped, which BMTRS80 puts together into
those files when it starts. See [docs/ROMS.txt](docs/ROMS.txt).

The Model 4P needs none.

## Disk operating systems

Each model starts its own DOS by itself: when drive :0 is empty (or holds
another model's), BMTRS80 puts the model's in it from the card's `disks`
folder. Roy Soltoff and William Schroeder let anyone redistribute LDOS and
LS-DOS ([Tim Mann's site](https://tim-mann.org/misosys.html)):

| Model     | DOS                                        | On the card |
|-----------|--------------------------------------------|-------------|
| Model I   | LDOS 5.3.1 (`ld1-531.dsk`)                 | Yes |
| Model III | LDOS 5.3.1 (`ld3-531.dsk`)                 | Yes |
| Model 4   | LDOS 5.3.1 (`ld3-531.dsk`), in its Model III mode | Yes |
| Model 4P  | LS-DOS 6.3.1 (`ld4-631.dsk`)               | No |

LS-DOS 6.3.1 isn't on the card because its disk also has Microsoft's Model
4 BASIC: get the Model 4 disk image (`ld4-631.zip`) from Tim Mann's site
and put `ld4-631.dsk` in the `disks` folder. Their dates end in 2011
(LDOS shows 2026 as 1926).

## Supported hardware

Every Pi the family runs on: the **Raspberry Pi 4 Model B and Pi 400**
(`kernel8-rpi4.img`, 64-bit), the **Raspberry Pi 5, Pi 500 and Pi 500+**
(`kernel_2712.img`, 64-bit), the **Raspberry Pi 3 Model B, B+ and A+ and
the Pi Zero 2 W** (`kernel8-32.img`), the **Pi 2 Model B** (`kernel7.img`)
and the **Pi Zero and Zero W** (`kernel.img`). The TRS-80's Z80 at 1.77 to
4 MHz is light work. It has been run on a Pi 5 and a Pi 4, every model
at full speed; the Pi Zero, Zero 2 W, 2 and 3 haven't been tried yet. The
menu shows the speed, as a percentage of the real machine's. On the Pi 4 and 5 the display runs at
60 Hz, and the CRT effect and smooth scaling are drawn by the 3D GPU. See
[docs/PI4.md](docs/PI4.md) and [docs/PI5.md](docs/PI5.md).

## Getting started

1. Format an SD card as FAT32.
2. Copy the contents of a release zip (or of `build/sdcard/` after building)
   to the root of the card.
3. Copy your ROMs to the card's `roms` folder, and `ld4-631.dsk` to `disks`
   for the Model 4P (see above).
4. Boot the Pi with a USB keyboard connected. The first time, it is a Model
   I starting LDOS 5.3.1 if `level2.rom` is there, and otherwise a Model
   4P starting LS-DOS. Press **F12** for the menu: *Machine* changes the
   model (and its DOS), *Disks* puts disks in the drives.

## Keys

| Key           | On the TRS-80                                            |
|---------------|----------------------------------------------------------|
| F12           | BMTRS80's menu (Shift+F12 saves a screen capture)        |
| F7            | SDLTRS's menu (models, memory, clones, hard disks...)    |
| Esc           | Break                                                    |
| Home, Delete  | Clear                                                    |
| Arrow keys    | The arrow keys                                           |
| F1 to F3      | The Model III and 4's F1 to F3 (on a Model I: _ \ ])     |
| Left Ctrl     | Ctrl (Model 4), Clear (Model III)                        |
| F10           | The reset button (Shift+F10 switches it off and on)      |
| F11           | SDLTRS's list of its keys                                |

Gamepads are the joystick: the left stick or D-pad moves, **A** or **B**
fires, **X** types Space, **Y** and **Start** Enter. **Home**, or
**Select+Start** together, opens the menu, where the D-pad moves, **A**
chooses and **B** goes back.

See the [User Guide](docs/USER_GUIDE.md) for all the details, including the
options in `cmdline.txt` and the GPIO joystick wiring. All the documents are
listed in [docs/README.md](docs/README.md).

## Building

```
./build_sdcard.sh
```

builds everything (the kernels for all the boards; `./build_sdcard.sh pi4`
builds one) and stages the SD card files in `build/sdcard/`. It works on
Linux and macOS. See [docs/BUILDING.md](docs/BUILDING.md).

BMTRS80 can also run on a PC, in a simulator, for testing and debugging
(with gdb, lldb or strace), and live in a web page: see
[docs/SIMULATOR.md](docs/SIMULATOR.md).

## How it fits together

```
src/main.cpp, kernel.cpp   Circle kernel: USB, GPIO, SD card; runs SDLTRS on core 1
src/fbl.cpp                Display (dispmanx layer, optional CRT shader), from BMC64
src/vchiqsound*.cpp        Sound over HDMI or the headphone jack, from BMC64
src/network.cpp, webui/    Ethernet / Wi-Fi and the web UI, from BMC64
src/host.h                 What the kernel offers the emulator
src/port/platform.c        The front end: starting SDLTRS, its hooks, settings
src/port/compat/SDL.h      The part of SDL 1.2 SDLTRS uses...
src/port/sdl_shim.c        ...done on the Pi: surfaces, events, clock, sound
src/port/screen.c          SDLTRS's screen to the display
src/port/audio.c           The sound output
src/port/input.c           Keyboard, mouse, gamepads and GPIO joysticks into SDLTRS
src/port/roms.c            The ROMs on the card
src/port/menu.c, osd.c     The menu, drawn in the Model 4's characters
src/port/profiles.c, media.c  Profiles; the drives and what is in them
src/update/                The updater, from BMC64
src/port/usbsticks.c       USB sticks in the menu's file browser (with fswrap.c)
src/port/sdltrs.mk         SDLTRS's source list
third_party/sdltrs         SDLTRS (a copy of its source)
third_party/zlib           zlib (submodule)
third_party/circle-stdlib  Circle and newlib (submodule)
src/av/, src/v3d/, src/kms Shared Pi 4/5 video, GPU and display drivers
tools/hostsim              Runs the emulator port on a PC for testing
```

SDLTRS is used unmodified: everything specific to BMTRS80 is in `src/`.

## Licence

BMTRS80 is free software under the GNU General Public License version 3;
see [LICENSE](LICENSE). It includes software from other projects under
their own licences (SDLTRS under the BSD 2-Clause licence, with xtrs's
notices); see [docs/THIRD_PARTY.md](docs/THIRD_PARTY.md).
