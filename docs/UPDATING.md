# Updating SDLTRS and Circle

## SDLTRS

`third_party/sdltrs` is a copy of SDLTRS's source from
https://codeberg.org/JenGun/SDLTRS (Jens Guenther's, with releases on
SourceForge as sdltrs), at the commit in `third_party/sdltrs/COMMIT`. It is
kept here, not a git submodule, so that a build doesn't depend on Codeberg.
It is used unmodified; everything specific to
BMTRS80 is in `src/port/`:

| File | What it has to do with SDLTRS |
|---|---|
| `src/port/sdltrs.mk` | The list of SDLTRS source files to compile (its `src/Makefile`, without `main.c`, the debugger and the X11 clipboard), and its compiler options (`-DNOX -DAUDIO`) |
| `src/port/compat/SDL.h` | The SDL 1.2 functions, types and constants SDLTRS uses, with SDL 1.2's values |
| `src/port/sdl_shim.c` | Those functions on the Pi. SDLTRS's SDL 1.2 code (its `#ifndef SDL2` parts) is what runs |
| `src/port/compat/sys/termios.h` | What `trs_uart.c` needs from termios, which circle-newlib lacks |
| `src/port/platform.c` | Starts SDLTRS as its `main.c` does; calls `trs_reset()`, `trs_disk_insert()`, `trs_state_save()` and the rest |
| `src/port/input.c` | Calls `trs_joy_hat()`, `trs_joy_button_down()` and `trs_joy_button_up()` |
| `tools/make_font.py` | Reads `src/trs_chars.c` for the menu's font |

To move to a newer SDLTRS:

1. Run `tools/update_sdltrs.sh <commit>`, which fetches it from Codeberg.
2. Compare `src/Makefile`'s `SRCS` with `SDLTRS_SRCS` in
   `src/port/sdltrs.mk`, and build: a function SDLTRS starts to use from
   SDL shows as a missing symbol, to add to `compat/SDL.h` and
   `sdl_shim.c`. Check `main.c` against `bmtrs80_main()`, and
   `trs_options.c`'s option names against `write_first_config()`.
3. Build and test on the PC first: `tools/hostsim/run_tests.sh` (with
   `BMTRS80_ROMS` set to a folder with MAME's TRS-80 sets), and try some
   programs in the live simulator (`tools/hostsim/live.sh`). Then build
   the kernels (`./build_sdcard.sh`) and try them on a Pi.
4. Update the commit in `docs/THIRD_PARTY.md`, and `sdcard/licenses/sdltrs.txt`
   if its licences changed, and commit:

   ```
   git add third_party/sdltrs src/port docs/THIRD_PARTY.md sdcard/licenses/sdltrs.txt
   git commit -m "Update SDLTRS to <commit>"
   ```

## circle-stdlib (Circle and newlib)

circle-stdlib is a submodule in `third_party/circle-stdlib`, pinned to the
same revision BMC64 uses. `make_all.sh` resets Circle and circle-newlib
(Circle's C library) and applies the patches in `src/patches/` to them
before building: `circle_*.diff` to Circle (multi-core and the USB FIQ,
`BUG_ON` off for VCHIQ on core 1, Logitech Bolt keyboards, the TCP receive
window for the web UI's uploads, FatFs's fast seek) and `newlib_*.diff` to
circle-newlib (fast seek in big files, 64-bit file positions). Each is
described in `src/patches/README.md`.

To update, move the submodule to a new circle-stdlib release, run
`git submodule update --init --recursive`, then `./build_sdcard.sh`. If a
patch no longer applies, update it from the matching BMC64 patch or by
hand. `src/fbl.cpp` and `src/vchiqsoundbasedevice.cpp` use Circle's VC4
addon and may need the same changes BMC64 makes when it updates Circle.
