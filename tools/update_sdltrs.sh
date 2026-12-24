#!/bin/bash
#
# update_sdltrs.sh - replaces BMTRS80's copy of SDLTRS's source.
#
# This file is part of BMTRS80, a bare metal TRS-80 emulator for the
# Raspberry Pi. See LICENSE for licensing details.
#
# third_party/sdltrs is a copy of the parts of SDLTRS that BMTRS80 needs,
# unmodified, so that a build downloads nothing from Codeberg. This fetches
# another commit of it (see docs/UPDATING.md):
#
#   tools/update_sdltrs.sh COMMIT [REPOSITORY]
#

set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
DEST=$ROOT/third_party/sdltrs
# What is kept: the source, its licences, and the source of the free ROMs
# in it.
FILES=(LICENSE xtrs.LICENSE README.md CHANGELOG.md src utilities/xtrsrom4p.README
       utilities/xtrsrom4p.z80 utilities/fakerom.z80)

if [ $# -lt 1 ] || [ $# -gt 2 ]
then
    echo "Usage: $0 COMMIT [REPOSITORY]" >&2
    exit 2
fi

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
git clone -q "${2:-https://codeberg.org/JenGun/SDLTRS.git}" "$WORK/clone"
mkdir "$WORK/sdltrs"
git -C "$WORK/clone" archive "$1" "${FILES[@]}" | tar -x -C "$WORK/sdltrs"
git -C "$WORK/clone" rev-parse "$1^{commit}" > "$WORK/sdltrs/COMMIT"
rm -rf "$DEST"
cp -R "$WORK/sdltrs" "$DEST"
echo "third_party/sdltrs is now SDLTRS $(cat "$DEST/COMMIT")"
