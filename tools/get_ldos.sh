#!/bin/bash
#
# get_ldos.sh DIR - puts LDOS 5.3.1 for the Model I and Model III on the SD
# card staged in DIR: DIR/disks/ld1-531.dsk and ld3-531.dsk, with Roy
# Soltoff's and William Schroeder's permission notice (each zip's comment)
# in DIR/licenses/ldos.txt.
#
# The zips are Tim Mann's (https://tim-mann.org/misosys.html), fetched once
# into ~/.cache/bmtrs80 and checked against their SHA-256s. BMTRS80 puts
# the model's DOS in drive :0 when it is empty (src/port/platform.c). LS-DOS
# 6.3.1 for the Model 4 (ld4-631.zip) is not put on the card: its disk also
# has Microsoft's Model 4 BASIC.
#
# This file is part of BMTRS80, a bare metal TRS-80 emulator for the
# Raspberry Pi. See LICENSE for licensing details.
#
set -eu

DIR=$1
CACHE=${BMTRS80_CACHE:-$HOME/.cache/bmtrs80}
mkdir -p "$CACHE" "$DIR/disks" "$DIR/licenses"

fetch() {
    local zip=$1 sha=$2
    if [ ! -f "$CACHE/$zip" ]; then
        # Tries again if the site doesn't answer: a build needs these.
        curl -sSfL --retry 5 --retry-all-errors --retry-delay 5 \
             --connect-timeout 20 --max-time 120 \
             -o "$CACHE/$zip.part" "https://tim-mann.org/trs80/$zip"
        mv "$CACHE/$zip.part" "$CACHE/$zip"
    fi
    if [ "$(shasum -a 256 "$CACHE/$zip" | cut -d' ' -f1)" != "$sha" ]; then
        echo "get_ldos.sh: $CACHE/$zip isn't the one expected (SHA-256)" >&2
        exit 1
    fi
}

fetch ld1-531.zip cd426b043292e71c0d97059ad9e59931596b74cd3c51fa27a93b920ddc189d84
fetch ld3-531.zip 9d2fe0cc4e8d5f32fbbafa422e0df6fffbb9e9e837efc6fdb45a0a476f84651b

unzip -qo "$CACHE/ld1-531.zip" ld1-531.dsk -d "$DIR/disks"
unzip -qo "$CACHE/ld3-531.zip" ld3-531.dsk -d "$DIR/disks"
chmod u+w "$DIR/disks/ld1-531.dsk" "$DIR/disks/ld3-531.dsk"

{
    printf 'LDOS 5.3.1 (disks/ld1-531.dsk, the Model I, and disks/ld3-531.dsk, the\r\n'
    printf 'Model III), from Tim Mann'"'"'s site: https://tim-mann.org/misosys.html\r\n\r\n'
    printf 'The permission notice of ld1-531.zip:\r\n\r\n'
    unzip -z "$CACHE/ld1-531.zip" | tail -n +2 | sed 's/$/\r/'
    printf '\r\nThe permission notice of ld3-531.zip:\r\n\r\n'
    unzip -z "$CACHE/ld3-531.zip" | tail -n +2 | sed 's/$/\r/'
} > "$DIR/licenses/ldos.txt"
