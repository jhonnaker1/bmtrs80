# Build Instructions

BMTRS80 builds on Linux (Debian, Ubuntu, WSL) and macOS.

## Prerequisites

On Debian or Ubuntu:

```
sudo apt-get install build-essential git python3 curl xz-utils
```

On macOS (Apple silicon or Intel), with the Xcode command line tools and
[Homebrew](https://brew.sh):

```
xcode-select --install
brew install bash gnu-getopt
```

circle-stdlib's `configure` needs bash 4 or later and GNU `getopt`, which
`make_all.sh` puts first on the PATH on macOS. newlib's build would like
`makeinfo` (texinfo) for its manuals and Circle's Wi-Fi firmware download
uses `wget`; without them, `make_all.sh` and `make_wifi_firmware.sh` use
stand-ins (the manuals aren't needed, and `curl` does the download).

The Arm GNU Toolchain 15.2.rel1 is downloaded into
`~/.cache/bmtrs80/toolchains` the first time a build needs it
(`get_gnu_toolchain.sh`), built for your computer (Linux or macOS):
`arm-none-eabi` for the 32-bit Pi Zero, 2 and 3 kernels, `aarch64-none-elf`
for the 64-bit Pi 4 and 5 kernels. If it can't be downloaded,
`BMTRS80_ALLOW_ANY_TOOLCHAIN=1` lets the build use whatever
`arm-none-eabi-gcc` (or `aarch64-none-elf-gcc`) is on the PATH.

## Downloading the files

```
git clone --recursive https://github.com/jhonnaker1/bmtrs80.git
```

or, in an existing clone, `git submodule update --init --recursive`.

## Building an SD card

```
./build_sdcard.sh
```

builds everything from clean and stages the boot partition in
`build/sdcard`, with a kernel for each board: `kernel8-32.img` for the Pi 3
and Pi Zero 2 W, `kernel7.img` for the Pi 2, `kernel.img` for the Pi Zero
and Zero W, `kernel8-rpi4.img` (with `armstub8-rpi4.bin`) for the Pi 4 B
and Pi 400, and `kernel_2712.img` for the Pi 5, Pi 500 and Pi 500+.
`./build_sdcard.sh pi3`, `./build_sdcard.sh pi2`, `./build_sdcard.sh pi0`,
`./build_sdcard.sh pi4` or `./build_sdcard.sh pi5` builds just one, and
`./build_sdcard.sh pi4 pi5` several. Copy the contents of that folder to the root of a FAT32
formatted SD card.

The PC tests (`tools/hostsim`, `tools/pi4kms`, `tools/pi4scaler`,
`tools/cardcache` and `tools/update`, below) run first, and the build stops if any of them fails; `--skip-tests` leaves
them out.

While developing, `./build_sdcard.sh --skip-patches` keeps the third party
libraries already built and only rebuilds the kernel, which takes seconds.
The libraries are built for one board at a time, so without a board it
rebuilds the kernel for the board built last; a board they aren't built for
is built from clean. With
[networking](USER_GUIDE.md#networking-and-the-web-ui) on, a new kernel can
then be uploaded to the Pi from the web UI and the Pi
rebooted from there, without touching the SD card.

## The individual steps

1. `./clean_all.sh` cleans everything, including the third party builds,
   and resets Circle to its pinned revision.
2. `./make_all.sh [pi0|pi2|pi3|pi4|pi5] [--skip-patches]` applies `src/patches/` to
   Circle, builds circle-stdlib (Circle and newlib) and the Circle addons
   for one board (pi3 if none is given), then the kernel: `kernel8-32.img`
   for pi3, `kernel7.img` for pi2, `kernel.img` for pi0 (Circle's Raspberry
   Pi 1), `kernel8-rpi4.img` (64-bit) for pi4,
   which also builds Circle's `armstub8-rpi4.bin`, `kernel_2712.img`
   (64-bit) for pi5. It only needs running again after
   `clean_all.sh` or a change to the patches or circle-stdlib. To change
   board, run `clean_all.sh` first (make_all.sh refuses otherwise).
3. `source get_gnu_toolchain.sh && make` rebuilds just the kernel (for the
   Pi 4 and 5: `BMTRS80_AARCH=64 source get_gnu_toolchain.sh && make`).
4. `./make_wifi_firmware.sh DIR` puts the Wi-Fi firmware in `DIR/firmware`
   (`build_sdcard.sh` does this).

The Pi 3 kernel also runs on the Pi Zero 2 W. `config.txt` has a section
per board that picks its kernel. The Pi Zero has one core, so its kernel
runs the emulator on core 0 and looks after USB between frames, where the
other boards use core 1 for the emulator. See [PI4.md](PI4.md) and [PI5.md](PI5.md)
for how the Pi 4 and 5 builds differ.

## Testing on a PC

`tools/hostsim` builds the emulator port (SDLTRS plus `src/port/`) for
the PC, with a simulated display, sound and input in place of the Raspberry
Pi. It runs scripted tests on the Model 4P's free boot ROM (Tandy's can't
be shipped): the first settings, the screen, the sound at 44.1 and 48 kHz,
the menu, saved settings and states, the joystick, SDLTRS's menu, web UI
requests, USB sticks, the power key, screen captures, profiles, the video
mode, the clock and the updater's screen. It fetches LS-DOS 6.3.1 from Tim
Mann's site into `~/.cache/bmtrs80` to start it, list a disk and write to
one. With `BMTRS80_ROMS` set to a folder with MAME's `trs80l2` and
`trs80m3` sets, the Model I and III also start BASIC and run a program
(see [SIMULATOR.md](SIMULATOR.md)).

```
tools/hostsim/run_tests.sh
```

Screenshots (`.ppm`) are written to `tools/hostsim/out/`.

To play with the port on the PC, run it live:

```
tools/hostsim/live.sh
```

and open http://127.0.0.1:8064/ in a browser: the screen, keyboard,
sound and gamepads (through the browser's Gamepad API) are in the page. The
simulator's SD card is `tools/hostsim/out/live`, set up as the Pi's. This
runs BMTRS80's port and SDLTRS on the PC, not the Pi kernel (no emulator
shows the Pi's VideoCore display). The web page is served on 127.0.0.1
only.

The simulator can also be driven by a script of key presses, typing
and screenshots; see the top of `tools/hostsim/host_sim.c` for the
commands. [SIMULATOR.md](SIMULATOR.md) has more: setting it up, debugging
it with gdb, lldb or strace, and getting a log from the Pi.

`tools/pi4scaler` tests the shared Pi 4/5 ARM smooth scaling and CRT shader
(`src/av/scaler.*`): every pixel is checked against crt-pi worked out in
floating point, and the pictures are written to `tools/pi4scaler/out/`.
It also tests where the picture goes on the display (`src/av/layout.h`).
`tools/pi4kms` tests the Pi 4/5 direct display drivers (`src/kms/`, see
[PI4.md](PI4.md) and [PI5.md](PI5.md)): shared filter kernels, EDID, mode
choice, HDMI packets and audio clocks, each board's display lists and PHY
settings, and how frames are paced.
Both come from BMA800XL. `tools/cardcache` tests the cache for the SD card
and USB sticks (`src/patches/circle_fatfs_sectorcache_patch.diff`) on disks
in memory.

```
tools/pi4scaler/run_tests.sh
tools/pi4kms/run_tests.sh
tools/cardcache/run_tests.sh
```

`tools/update/test/run_tests.py` builds the BMTRS80 Updater (`src/update/`)
with the PC's C compiler (`cc`, or `HOST_CC`, with AddressSanitizer) and runs
it on test cards: updates, downgrades, repairs, bad packages and a power cut
at every step. With Node.js on the PATH it also tests the web UI's Update
page. `--cache DIR` adds a test with two real releases (see the script).

```
python3 tools/update/test/run_tests.py
```

## The web UI

The web UI's pages are in `src/webui/assets/`. They are compiled into the
kernel through `src/webui/webui_assets.c`, which the Makefile regenerates
with `tools/gen_webui_assets.py` whenever an asset changes. To see them on a
PC, with a mock BMTRS80 behind them, run `tools/webui_dev_server.py`.

## The BMTRS80 Updater

The updater ([UPDATER.md](UPDATER.md)) is configured by `updater.cfg` in the
top folder:

| `updater` | What is built |
| --- | --- |
| `on` | The updater and the web UI's Update page. |
| `kernel_only` | The updater only, with no Update page: an update is a release zip copied to the card as `bmtrs80-update.zip`. |
| `off` | No updater: `src/update/` is left out, `bmtrs80-update.zip` is ignored, there is no Update page, the SD card gets no `bmtrs80-manifest.txt`, and the updater's tests and release check are skipped. No `updater.cfg` is the same. |

`repo` is the GitHub repository whose releases are official. The Update page
lists and trusts its releases, and `make_all.sh` runs
`tools/update/gen_update_manifest.py sync`, which adds newly published
releases to `release/manifest_history.txt` and `release/release_digests.txt`;
commit those. Leave `repo` empty to never contact GitHub. A fork with its own
releases sets `repo` to its repository, empties `release/release_digests.txt`
and runs `gen_update_manifest.py seed`.

`build_sdcard.sh` writes `bmtrs80-manifest.txt` (this version's files and
every earlier release's) into `build/sdcard`, so release zips carry it. See
[tools/update/GEN_UPDATE_MANIFEST.md](../tools/update/GEN_UPDATE_MANIFEST.md).

To try an update before a release:

```
./build_test_update.sh [version]
```

turns `build/sdcard` into `build/bmtrs80-update.zip`, labelled one version
above `VERSION` (the same version is a repair, a lower one a downgrade). Put
it in the top folder of a card running a build with the updater, by hand or
with the web UI's Update page (which warns that it isn't an official
release), and boot.

## Layout

| Path                         | What                                        |
|------------------------------|---------------------------------------------|
| `src/main.cpp`, `kernel.*`   | Circle kernel; USB, GPIO, SD card, cores    |
| `src/network.*`              | Ethernet / Wi-Fi start up (from BMC64)      |
| `src/network_time_sync.*`    | Clock from the network (from BMC64)         |
| `src/webui/`                 | Web UI server, file manager and pages (from BMC64) |
| `src/sdcard/`                | SD card helpers used by the web UI (from BMC64) |
| `src/fbl.*`, `crt_pi_*`      | Display layer and CRT shaders (from BMC64)  |
| `src/vchiqsound*`            | Sound through the VideoCore (from BMC64)    |
| `src/options.*`              | `cmdline.txt` options                       |
| `src/host.h`                 | Interface between kernel and emulator       |
| `src/port/platform.c`        | The front end: starting SDLTRS with its settings, its hooks (the screen, sound, input and menu while it runs), web UI requests |
| `src/port/compat/SDL.h`      | The part of SDL 1.2 SDLTRS uses, SDL's names and values (and `sys/termios.h` for its serial port) |
| `src/port/sdl_shim.c`        | That part of SDL on the Pi: surfaces, events from the USB keyboard and mouse, the clock, the sound callback |
| `src/port/screen.c`          | SDLTRS's screen and the monitor's colour to the display |
| `src/port/audio.c`           | SDLTRS's sound to the output, kept about half full |
| `src/port/input.c`           | Keyboard, mouse, gamepads and GPIO joysticks into SDLTRS |
| `src/port/roms.c`            | The ROMs on the card, made from MAME's chips |
| `src/port/menu.c`, `osd.c`, `font_trs.h` | The menu, its on-screen display and font (`tools/make_font.py`) |
| `src/port/fswrap.c`          | SDLTRS's file calls on the Pi (`--wrap`): `stat()` of the card's root, which FatFs can't do, and the USB sticks' folders |
| `src/port/usbsticks.c`       | USB sticks in the menu's file browser; pulling one out takes its disks out |
| `src/port/profiles.c`, `media.c` | Profiles; the drives and what is in them |
| `src/port/screen_capture.c`, `webjob.c` | Screen captures; what the web UI asks of the emulator |
| `src/port/videomode.c`       | `video.txt`, the display's mode              |
| `src/update/`                | The BMTRS80 Updater (from BMC64, through BMA800XL and BMAmiga) |
| `src/port/posix_extra.c`     | `access()`, `chmod()`, `umask()` for newlib |
| `src/port/sdltrs.mk`         | Which SDLTRS sources are built, and how     |
| `src/patches/`               | Changes applied to Circle and circle-newlib by `make_all.sh` |
| `src/pi45/`                  | Pi 5 fan control and power button           |
| `sdcard/`                    | Files for the SD card                       |
| `third_party/sdltrs`         | SDLTRS (a copy of its source, see [UPDATING.md](UPDATING.md)) |
| `third_party/zlib`           | zlib (submodule)                            |
| `third_party/circle-stdlib`  | Circle and newlib (submodule)               |
| `third_party/ldos`           | LDOS 5.3.1, for the SD card                 |
| `src/av/`                    | Shared Pi 4/5 video, ARM scaling / CRT shader and sound |
| `src/v3d/`                   | Shared Pi 4/5 GPU driver and CRT rendering  |
| `src/kms/common/`            | Shared Pi 4/5 filter kernels and mode calculations |
| `src/kms/pi4/`               | Pi 4 direct display driver and PHY          |
| `src/kms/pi5/`               | Pi 5 direct display driver and PHY          |
| `tools/hostsim`              | PC test harness                             |
| `tools/update`               | The updater's release tools and PC tests    |
| `tools/webui_dev_server.py`  | The web UI on the PC, with a mock API       |
| `release/`                   | The updater's history of every release's files |
| `tools/pi4scaler`            | PC test of shared Pi 4/5 ARM scaling and CRT rendering |
| `tools/cardcache`            | PC test of the SD card and USB stick cache  |
| `tools/pi4kms`               | PC test of Pi 4/5 display driver calculations |
