#!/bin/bash
#
# build_sdcard.sh
#
# BMC64 - A bare metal Commodore emulator for Raspberry Pi
# Copyright (C) 2026 aminch <https://github.com/aminch>
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program.  If not, see <https://www.gnu.org/licenses/>.
#
# Modified for BMA800XL from BMC64's build_sdcard.sh: rewritten for
# BMA800XL's boards, the PC tests and BMA800XL's SD card files.
#
# Modified for BMApple2, BMAtariST, BMTI994A and BMTRS80.
#
# Builds everything and stages the files for the SD card's boot partition in
# build/sdcard. Copy the contents of that folder to the root of a FAT32
# formatted SD card.
#
#   ./build_sdcard.sh [pi0|pi2|pi3|pi4|pi5 ...] [--skip-patches] [--skip-tests]
#
#   pi3     kernel8-32.img: Pi 3 and Pi Zero 2 W
#   pi2     kernel7.img: Pi 2
#   pi0     kernel.img: Pi Zero and Zero W
#   pi4     kernel8-rpi4.img and armstub8-rpi4.bin: Pi 4 B and Pi 400
#   pi5     kernel_2712.img: Pi 5, Pi 500 and Pi 500+
#   (none)  all of them, as a release has
#
# Several boards can be given, e.g. ./build_sdcard.sh pi4 pi5.
#
# The PC tests (tools/hostsim, tools/pi4kms, tools/pi4scaler, and
# tools/update/test when the updater is built in) run first, and the build stops if any of them fails. --skip-tests leaves
# them out. GitHub's CI runs them on a runner of their own, and builds each
# board on its own runner (.github/workflows, from BMA800XL).
#
# Without --skip-patches each board is built from clean_all.sh. With it, the
# third party libraries already built are kept and only the kernel is
# rebuilt, which is much quicker while developing. The libraries are built
# for one board at a time, so --skip-patches without a board rebuilds the
# board they were last built for, and a board they aren't built for is
# built from clean. With several boards, the one they are built for is
# built first.
#

set -euo pipefail

SRC_DIR=$(cd "$(dirname "$0")" && pwd)
BUILD_DIR="$SRC_DIR/build"
STAGING_DIR="$BUILD_DIR/sdcard"
# circle-stdlib's configure writes the board (RASPPI) into Circle's Config.mk.
CIRCLE_CONFIG="$SRC_DIR/third_party/circle-stdlib/libs/circle/Config.mk"
# The BMTRS80 Updater is built in (updater.cfg, see docs/BUILDING.md).
UPDATER_KERNEL=$(python3 "$SRC_DIR/tools/update/updater_cfg.py" kernel)
ALL_BOARDS=(pi0 pi2 pi3 pi4 pi5)
BOARDS=()
SKIP_PATCHES=0
SKIP_TESTS=0

for arg in "$@"
do
    case "$arg" in
        pi0|pi2|pi3|pi4|pi5)
            if [[ " ${BOARDS[*]:-} " != *" $arg "* ]]
            then
                BOARDS+=("$arg")
            fi
            ;;
        --skip-patches) SKIP_PATCHES=1 ;;
        --skip-tests) SKIP_TESTS=1 ;;
        *) echo "Usage: $0 [pi0|pi2|pi3|pi4|pi5 ...] [--skip-patches] [--skip-tests]" >&2; exit 1 ;;
    esac
done

cd "$SRC_DIR"

# The board circle-stdlib is built for (pi0, pi2, pi3, pi4, pi5), if any.
# Circle calls the Pi Zero the Pi 1.
built_board() {
    local raspi
    raspi=$(sed -n 's/^RASPPI = //p' "$CIRCLE_CONFIG" 2>/dev/null || true)
    if [ "$raspi" = "1" ]
    then
        echo "pi0"
    elif [ -n "$raspi" ]
    then
        echo "pi$raspi"
    fi
}

kernel_name() {
    case "$1" in
        pi0) echo kernel.img ;;
        pi2) echo kernel7.img ;;
        pi3) echo kernel8-32.img ;;
        pi4) echo kernel8-rpi4.img ;;
        pi5) echo kernel_2712.img ;;
    esac
}

if [ "${#BOARDS[@]}" -eq 0 ]
then
    if [ "$SKIP_PATCHES" -eq 1 ] && [ -n "$(built_board)" ]
    then
        BOARDS=("$(built_board)")
    else
        BOARDS=("${ALL_BOARDS[@]}")
    fi
fi

# The board the libraries are built for goes first, before another board's
# clean removes them.
if [ "$SKIP_PATCHES" -eq 1 ] && [ -n "$(built_board)" ]
then
    first=$(built_board)
    if [[ " ${BOARDS[*]} " == *" $first "* ]]
    then
        rest=()
        for board in "${BOARDS[@]}"
        do
            if [ "$board" != "$first" ]
            then
                rest+=("$board")
            fi
        done
        BOARDS=("$first" ${rest[@]+"${rest[@]}"})
    fi
fi

# The PC tests (tools/hostsim, on SDLTRS's free Model 4P boot ROM).
if [ "$SKIP_TESTS" -eq 0 ]
then
    echo "=============================================================="
    echo "RUNNING TESTS"
    echo "=============================================================="
    run_tests() {
        if ! "$@"
        then
            echo "BUILD FAILED: $1 failed." >&2
            exit 1
        fi
    }
    run_tests "$SRC_DIR/tools/hostsim/run_tests.sh"
    run_tests "$SRC_DIR/tools/pi4kms/run_tests.sh"
    run_tests "$SRC_DIR/tools/pi4scaler/run_tests.sh"
    run_tests "$SRC_DIR/tools/cardcache/run_tests.sh"
    if [ "$UPDATER_KERNEL" = "yes" ]
    then
        run_tests python3 "$SRC_DIR/tools/update/test/run_tests.py"
    fi
fi

# The SD card is staged once; each board's build adds its kernel.
rm -rf "$STAGING_DIR"
mkdir -p "$STAGING_DIR"

# Raspberry Pi firmware (with the Pi 5's overlays/ folder), Wi-Fi firmware
# and settings.
cp -r "$SRC_DIR"/sdcard/firmware/* "$STAGING_DIR/"
if ! "$SRC_DIR/make_wifi_firmware.sh" "$STAGING_DIR"
then
    echo "Wi-Fi firmware could not be fetched (it is cached once it has been)." >&2
    exit 1
fi
cp "$SRC_DIR/sdcard/config.txt" "$SRC_DIR/sdcard/video.txt" \
   "$SRC_DIR/sdcard/cmdline.txt" \
   "$SRC_DIR/sdcard/wpa_supplicant.conf.example" "$STAGING_DIR/"
cp "$SRC_DIR/LICENSE" "$STAGING_DIR/LICENSE.txt"
# The notices and licences of other projects' code in the kernels
# (docs/THIRD_PARTY.md).
cp -r "$SRC_DIR/sdcard/licenses" "$STAGING_DIR/"
cp "$SRC_DIR/docs/SDCARD_README.txt" "$STAGING_DIR/README.txt"

# Folders for the user's files. The file browser starts at the root. Each
# gets a README, which also keeps it in zip files and CI artifacts (GitHub
# drops empty folders).
folder_readme() {
    mkdir -p "$STAGING_DIR/$1"
    printf '%s\r\n' "$2" > "$STAGING_DIR/$1/README.txt"
}
folder_readme disks     "Floppy disk images for drives :0 to :3: JV1, JV3 or DMK (.dsk, .dmk). Insert them from the menu (F12, Disks) or start one from the web UI. LS-DOS 6.3.1 for the Model 4 is on Tim Mann's site (roms/README.txt)."
folder_readme programs  "TRS-80 programs (.cmd), loaded into memory and run from the menu (F12, Programs and Cassettes) or the web UI."
folder_readme cassettes "Cassette images (.cas, .cpt, .wav), for CLOAD (menu, F12, Programs and Cassettes)."
folder_readme harddisks "Hard disk images (.hdv), from SDLTRS's menu (F7)."
folder_readme states    "Saved states (menu, F12, Save State and Load State)."
folder_readme printer   "What the TRS-80 prints, if the printer is on in SDLTRS's menu (F7)."
# LDOS 5.3.1 for the Model I and III (free to redistribute), which
# BMTRS80 puts in drive :0 for those models.
if ! "$SRC_DIR/tools/get_ldos.sh" "$STAGING_DIR"
then
    echo "LDOS 5.3.1 could not be put on the card." >&2
    exit 1
fi
# The ROMs: Tandy's are copyrighted, so the user copies them here
# (docs/ROMS.txt says which).
mkdir -p "$STAGING_DIR/roms"
cp "$SRC_DIR/docs/ROMS.txt" "$STAGING_DIR/roms/README.txt"

for board in "${BOARDS[@]}"
do
    kernel=$(kernel_name "$board")
    echo "=============================================================="
    echo "BUILDING $board ($kernel)"
    echo "=============================================================="
    if [ "$SKIP_PATCHES" -eq 1 ] && [ "$(built_board)" = "$board" ]
    then
        if [ "$board" = "pi4" ] || [ "$board" = "pi5" ]
        then
            export BMTRS80_AARCH=64
        else
            export BMTRS80_AARCH=32
        fi
        source "$SRC_DIR/get_gnu_toolchain.sh"
        make -j"$(nproc)"
    else
        ./clean_all.sh --keep-sdcard
        ./make_all.sh "$board"
    fi

    if [ ! -f "$SRC_DIR/$kernel" ]
    then
        echo "Expected kernel was not created: $kernel" >&2
        exit 1
    fi
    # Circle halts at start, without a word, if the kernel (its BSS
    # included) ends past KERNEL_MAX_SIZE (make_all.sh's --kernel-max-size):
    # BMApple2 0.4.2 and earlier did, on every Pi. From BMApple2.
    if [ "$board" = "pi4" ] || [ "$board" = "pi5" ]
    then
        export BMTRS80_AARCH=64
        nm_tool=aarch64-none-elf-nm
        start=0x80000
    else
        export BMTRS80_AARCH=32
        nm_tool=arm-none-eabi-nm
        start=0x8000
    fi
    command -v "$nm_tool" >/dev/null 2>&1 || source "$SRC_DIR/get_gnu_toolchain.sh"
    elf=$SRC_DIR/${kernel%.img}.elf
    max=$(sed -n 's/.*-DKERNEL_MAX_SIZE=\(0x[0-9A-Fa-f]*\).*/\1/p' "$SRC_DIR/third_party/circle-stdlib/Config.mk" | head -1)
    end=$("$nm_tool" "$elf" | awk '$3 == "_end" {print $1}')
    if [ -z "$max" ] || [ -z "$end" ] || [ $(( 0x$end - start )) -gt $(( max )) ]
    then
        echo "$kernel is too big for KERNEL_MAX_SIZE (${max:-unknown}): raise --kernel-max-size in make_all.sh" >&2
        exit 1
    fi
    echo "$kernel: $(( (0x$end - start) / 1048576 )) MB of $(( max / 1048576 )) MB"
    cp "$SRC_DIR/$kernel" "$STAGING_DIR/"
    if [ "$board" = "pi4" ]
    then
        # Built by make_all.sh from Circle's boot/armstub; the next board's
        # clean removes it, so it is copied now.
        cp "$SRC_DIR/third_party/circle-stdlib/libs/circle/boot/armstub8-rpi4.bin" "$STAGING_DIR/"
    fi
done

# The updater's manifest, as a release has: this version's files plus every
# earlier release's (release/manifest_history.txt), which is left alone.
# GitHub's jobs, which build one board each, make it again once the boards'
# files are together (.github/workflows).
if [ "$UPDATER_KERNEL" = "yes" ] &&
   ! python3 "$SRC_DIR/tools/update/gen_update_manifest.py" release \
       --stage "$STAGING_DIR" --version "v$("$SRC_DIR/tools/version.sh" --semver)"
then
    echo "BUILD FAILED: could not create bmtrs80-manifest.txt." >&2
    exit 1
fi

if ! "$SRC_DIR/check_release_files.sh" "$STAGING_DIR"
then
    echo "BUILD FAILED: the SD card files in $STAGING_DIR are not complete." >&2
    exit 1
fi

echo "Staged boot partition files for ${BOARDS[*]} in $STAGING_DIR ($(tools/version.sh))"
