#!/bin/bash
#
# get_ldos.sh DIR - puts LDOS 5.3.1 for the Model I and Model III on the SD
# card staged in DIR: DIR/disks/ld1-531.dsk and ld3-531.dsk, with Roy
# Soltoff's and William Schroeder's permission notice (each zip's comment)
# in DIR/licenses/ldos.txt.
#
# The zips are Tim Mann's (https://tim-mann.org/misosys.html), kept in
# third_party/ldos and checked against their SHA-256s. BMTRS80 puts
# the model's DOS in drive :0 when it is empty (src/port/platform.c). LS-DOS
# 6.3.1 for the Model 4 (ld4-631.zip) is not put on the card: its disk also
# has Microsoft's Model 4 BASIC.
#
# This file is part of BMTRS80, a bare metal TRS-80 emulator for the
# Raspberry Pi. See LICENSE for licensing details.
#
set -eu

DIR=$1
LDOS=$(cd "$(dirname "$0")/../third_party/ldos" && pwd)
mkdir -p "$DIR/disks" "$DIR/licenses"

check() {
    if [ "$(shasum -a 256 "$LDOS/$1" | cut -d' ' -f1)" != "$2" ]; then
        echo "get_ldos.sh: $LDOS/$1 isn't the one expected (SHA-256)" >&2
        exit 1
    fi
}

check ld1-531.zip cd426b043292e71c0d97059ad9e59931596b74cd3c51fa27a93b920ddc189d84
check ld3-531.zip 9d2fe0cc4e8d5f32fbbafa422e0df6fffbb9e9e837efc6fdb45a0a476f84651b

unzip -qo "$LDOS/ld1-531.zip" ld1-531.dsk -d "$DIR/disks"
unzip -qo "$LDOS/ld3-531.zip" ld3-531.dsk -d "$DIR/disks"
chmod u+w "$DIR/disks/ld1-531.dsk" "$DIR/disks/ld3-531.dsk"

{
    printf 'LDOS 5.3.1 (disks/ld1-531.dsk, the Model I, and disks/ld3-531.dsk, the\r\n'
    printf 'Model III), from Tim Mann'"'"'s site: https://tim-mann.org/misosys.html\r\n\r\n'
    printf 'The permission notice of ld1-531.zip:\r\n\r\n'
    unzip -z "$LDOS/ld1-531.zip" | tail -n +2 | sed 's/$/\r/'
    printf '\r\nThe permission notice of ld3-531.zip:\r\n\r\n'
    unzip -z "$LDOS/ld3-531.zip" | tail -n +2 | sed 's/$/\r/'
} > "$DIR/licenses/ldos.txt"
