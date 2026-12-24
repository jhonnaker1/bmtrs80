#!/bin/bash
#
# Runs the emulator port on the PC (see host_sim.c) through a set of
# scripted tests and checks the results.
#
#   tools/hostsim/run_tests.sh
#   BMTRS80_ROMS=~/mame/roms tools/hostsim/run_tests.sh
#
# Tandy's ROMs can't be shipped, so most tests run the Model 4P on SDLTRS's
# free boot ROM (Tim Mann's), with no disk. LS-DOS 6.3.1 for the Model 4
# (Tim Mann's ld4-631.zip) is fetched into ~/.cache/bmtrs80 to boot it,
# list a disk and write to one; BMTRS80_LSDOS=path/ld4-631.zip uses a copy
# of it instead, and BMTRS80_LSDOS=none leaves it out. With BMTRS80_ROMS
# set to a folder with MAME's trs80l2.zip and trs80m3.zip (or the chips'
# files), the Model I and III start BASIC and run a program. Output,
# including screenshots (.ppm), goes to tools/hostsim/out/.
#

set -u

HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
OUT=$HERE/out
SIM=$HERE/build/bmtrs80_sim

make -s -C "$HERE" -j"$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 2)" || exit 1

rm -rf "$OUT"
mkdir -p "$OUT"

FAILED=0
pass() { echo "PASS  $1"; }
fail() { echo "FAIL  $1: $2"; FAILED=$((FAILED + 1)); }

# run NAME REFRESH CMDLINE SCRIPT [ROMS]: runs the simulator in out/NAME, a
# stand-in SD card with the ROM files of the folder ROMS (none by default)
# in its roms folder.
run() {
    local name=$1 refresh=$2 cmdline=$3 script=$4 roms=${5-}
    mkdir -p "$OUT/$name/roms"
    if [ -n "$roms" ] && [ ! -f "$OUT/$name/roms/.copied" ]; then
        cp "$roms"/* "$OUT/$name/roms/" 2>/dev/null
        touch "$OUT/$name/roms/.copied"
    fi
    (cd "$OUT/$name" && printf "$script" | BMTRS80_REFRESH=$refresh \
        BMTRS80_CMDLINE="root=. $cmdline" "$SIM" > log.txt 2>&1)
}

# check_log NAME REGEX MESSAGE: the log must contain REGEX
check_log() {
    if grep -Eq "$2" "$OUT/$1/log.txt"; then
        pass "$1: $3"
    else
        fail "$1" "$3 (see out/$1/log.txt)"
    fi
}

# check_cfg NAME FILE REGEX MESSAGE: out/NAME/FILE must have a line REGEX
check_cfg() {
    if grep -Eq "$3" "$OUT/$1/$2" 2>/dev/null; then
        pass "$1: $4"
    else
        fail "$1" "$4 (not in out/$1/$2)"
    fi
}

# check_text NAME REGEX MESSAGE: the TRS-80's screen (the script's "text"
# command, in the log) must have a line REGEX
check_text() {
    if sed -n '/screen:$/,/end of screen/p' "$OUT/$1/log.txt" | grep -Eq "$2"; then
        pass "$1: $3"
    else
        fail "$1" "$3 (see the screen in out/$1/log.txt)"
    fi
}

no_underruns() {
    if grep -q "underruns [1-9]" "$OUT/$1/log.txt"; then
        fail "$1" "audio underrun (see out/$1/log.txt)"
    else
        pass "$1: no audio underruns"
    fi
}

# sound_made NAME: something other than silence reached the output
sound_made() {
    local changes
    changes=$(grep "changing samples" "$OUT/$1/log.txt" | tail -1 | sed 's/.*changing samples \([0-9]*\).*/\1/')
    if [ "${changes:-0}" -gt 0 ]; then
        pass "$1: sound output"
    else
        fail "$1" "no sound reached the output"
    fi
}

# count NAME FILE R G B: how many pixels of that colour (as the RGB565
# frame buffer has it) the screenshot has
count() {
    python3 - "$OUT/$1/$2.ppm" "$3" "$4" "$5" <<'EOF'
import sys
try:
    data = open(sys.argv[1], 'rb').read()
except OSError:
    print(0)
    sys.exit(0)
parts = data.split(b'\n', 3)
px = parts[3]
r, g, b = (int(v) for v in sys.argv[2:5])
want = bytes([(r >> 3) * 255 // 31, (g >> 2) * 255 // 63, (b >> 3) * 255 // 31])
print(sum(1 for i in range(0, len(px), 3) if px[i:i + 3] == want))
EOF
}

# The menu's green (osd.c) and SDLTRS's text (its "white", 0xe0e0ff).
GREEN="51 255 102" WHITE="230 226 255"

# colour NAME FILE R G B MIN WHAT: at least MIN pixels of that colour
colour() {
    local n
    n=$(count "$1" "$2" $3 $4 $5)
    if [ "$n" -ge "$6" ]; then
        pass "$1: $7 ($2)"
    else
        fail "$1" "$7: only $n pixels in $2.ppm"
    fi
}

same() {
    if [ -f "$OUT/$1/$2.ppm" ] && [ -f "$OUT/$1/$3.ppm" ] && cmp -s "$OUT/$1/$2.ppm" "$OUT/$1/$3.ppm"; then
        pass "$1: $2 and $3 are the same"
    else
        fail "$1" "$2 and $3 differ"
    fi
}
differ() {
    if [ -f "$OUT/$1/$2.ppm" ] && [ -f "$OUT/$1/$3.ppm" ] && ! cmp -s "$OUT/$1/$2.ppm" "$OUT/$1/$3.ppm"; then
        pass "$1: $2 and $3 differ"
    else
        fail "$1" "$2 and $3 should differ"
    fi
}

# USB HID usages used below.
F12=0x45 F7=0x40 DOWN=0x51 UP=0x52 ENTER=0x28 ESC=0x29 POWER=0x66

# LINES FRAME LINE...: types each line (and Enter) from FRAME, 250 frames
# apart.
lines() {
    local f=$1
    shift
    for l in "$@"; do printf '%d type %s\\\\n\\n' "$f" "$l"; f=$((f + 250)); done
}
# KEY USAGE FRAME: press at FRAME, release two frames later
key() { printf '%d key %s 1\\n%d key %s 0\\n' "$2" "$1" $(($2 + 2)) "$1"; }
# HOLD USAGE FROM TO: held from FROM to TO
hold() { printf '%d key %s 1\\n%d key %s 0\\n' "$2" "$1" "$3" "$1"; }
# DOWNS N FRAME: N presses of Down from FRAME, four frames apart
downs() {
    local i
    for ((i = 0; i < $1; i++)); do key $DOWN $(($2 + i * 4)); done
}

echo "The Model 4P on SDLTRS's free boot ROM, no disk"
run boot 60 "" "300 text\n301 shot a.ppm\n310 audio\n311 quit\n"
check_log boot "wrote \./bmtrs80\.t8c" "SDLTRS's settings written the first time"
check_cfg boot bmtrs80.t8c "^model = 4P" "the Model 4P, which needs no ROM file"
check_cfg boot bmtrs80.t8c "^diskdir = \./disks/" "with the card's folders"
check_log boot "TRS-80 Model 4P" "it starts"
check_text boot "Boot sector not found" "the boot ROM looks for a disk"
check_log boot "view 644x492" "the 80x24 screen and its border, lines doubled"
colour boot a $WHITE 300 "SDLTRS's white text on the display"
no_underruns boot

echo "Sound at 44.1 and 48 kHz"
for rate in 44100 48000; do
    BMTRS80_SIM_RATE=$rate run sound$rate 60 "" "1000 audio\n1001 quit\n"
    line=$(grep "audio written" "$OUT/sound$rate/log.txt" | tail -1)
    max=$(echo "$line" | sed 's/.*after write max \([0-9]*\).*/\1/')
    cap=$(grep "sound open" "$OUT/sound$rate/log.txt" | head -1 | sed 's/.*, \([0-9]*\) frames.*/\1/')
    if [ -n "$max" ] && [ -n "$cap" ] && [ "$max" -le $((cap * 90 / 100)) ]; then
        pass "sound$rate: the sound buffer never fills ($max of $cap)"
    else
        fail sound$rate "the sound buffer filled: $line (capacity $cap)"
    fi
    no_underruns sound$rate
done

echo "Menu (F12)"
run menu 60 "" "100 shot before.ppm\n$(key $F12 110)130 shot menu.ppm\n$(key $ESC 140)160 shot after.ppm\n161 quit\n"
check_log menu "view 640x460" "F12 opens the menu"
colour menu menu $GREEN 5000 "in green"
differ menu before menu
same menu before after
run padmenu 60 "" '100 pad 0 0\n110 pad 0 0x0100\n114 pad 0 0\n130 quit\n'
check_log padmenu "view 640x460" "a gamepad's Home opens the menu"

echo "Settings are saved"
# Menu, Video (nine down), Show Disk Lights (four down): off.
run settings 60 "" "$(key $F12 100)$(downs 9 110)$(key $ENTER 150)$(downs 4 160)$(key $ENTER 190)$(key $F12 200)220 quit\n"
check_cfg settings bmtrs80.cfg "^disk_activity=0" "Video > Show Disk Lights saved to bmtrs80.cfg"
# Menu, Joystick (eight down), Joystick, two down from USB Gamepad 1.
run joystick 60 "" "$(key $F12 100)$(downs 8 110)$(key $ENTER 150)$(key $ENTER 160)$(downs 2 170)$(key $ENTER 180)$(key $F12 190)210 quit\n"
check_cfg joystick bmtrs80.cfg "^joystick=gpio1" "the joystick set to GPIO Joystick 1"
# Menu, Machine (six down), Model, two up from the 4P: the Model III, kept
# in bmtrs80.t8c.
run model 60 "" "$(key $F12 100)$(downs 6 110)$(key $ENTER 140)$(key $ENTER 150)$(key $UP 160)$(key $UP 164)$(key $ENTER 170)$(key $F12 190)300 text\n301 quit\n"
check_log model "BMTRS80: Model III" "the menu makes it a Model III"
check_cfg model bmtrs80.t8c "^model[[:space:]]*= 3" "kept in bmtrs80.t8c"

echo "SDLTRS's own menu (F7)"
run sdltrsmenu 60 "" "100 shot before.ppm\n$(key $F7 110)140 shot menu.ppm\n$(key $ESC 150)170 shot after.ppm\n171 quit\n"
differ sdltrsmenu before menu
same sdltrsmenu before after

echo "Save and load a state"
# The disk lights (which flicker) off, to compare the screens.
run states 60 "disk_activity=0" "100 shot saved.ppm\n$(key $F12 110)$(downs 2 120)$(key $ENTER 135)$(key $ENTER 145)$(key $F12 200)$(downs 1 210)$(key $ENTER 230)$(key $ENTER 240)400 shot loaded.ppm\n401 quit\n"
check_log states "saving \./states/state0\.t8s" "saved"
check_log states "loading \./states/state0\.t8s" "loaded"
[ -s "$OUT/states/states/state0.t8s" ] && pass "states: states/state0.t8s" || fail states "no states/state0.t8s"
same states saved loaded

echo "Web UI requests"
run reboot 60 "" '100 webui reboot\n160 quit\n'
check_log reboot "reboot requested" "reboots"
run coldstart 60 "" '100 webui coldstart\n160 quit\n'
check_log coldstart "Web UI: restart" "restarts the TRS-80"
run notadisk 60 "" '100 run ./x.txt\n160 quit\n'
check_log notadisk "is not a disk, program, cassette or state" "a file it can't start"

echo "The power key (Pi 400: Fn+F10) shuts down"
run powerkey 60 "" "$(key $POWER 100)160 quit\n"
check_log powerkey "Shutting down" "the power key"
check_log powerkey "power off requested" "powers off"

echo "USB sticks"
# The sticks are usb/, usb2/ and usb3/ here; the card's top folder lists
# a folder for each stick plugged in ("USB:"), and a path in it is the
# stick's (src/port/fswrap.c, usbsticks.c).
mkdir -p "$OUT/usbsticks/usb"
: > "$OUT/usbsticks/usb/game.dsk"
BMTRS80_USB=1 run usbsticks 60 "" '100 ls .\n101 stat ./USB:\n102 stat ./USB:/game.dsk\n103 ls ./USB:/\n104 stat ./USB2:\n300 usb 1 0\n360 ls .\n361 stat ./USB:\n400 quit\n'
check_log usbsticks "ls \\.:.* USB:" "the card's top folder lists USB:"
check_log usbsticks "frame 101: stat \\./USB:: dir" "USB: is a folder"
check_log usbsticks "stat \\./USB:/game\\.dsk: file" "and /USB:/game.dsk the stick's file"
check_log usbsticks "ls \\./USB:/: game\\.dsk" "the stick's folder lists its files"
check_log usbsticks "stat \\./USB2:: missing" "no second stick, no USB2:"
check_log usbsticks "frame 361: stat \\./USB:: missing" "the stick pulled out: USB: is gone"
# The web UI starts a file on a stick by the stick's own path, "USB:/x.dsk";
# it goes in as the card's folder for it, /USB:/x.dsk.
BMTRS80_USB=1 run usbstart 60 "" '300 run USB:/game.dsk\n400 quit\n'
check_log usbstart "Web UI: starting /USB:/game\\.dsk" "the web UI starts a disk on a stick as /USB:/game.dsk"

echo "The shortest sound buffer (Pi 4 and 5)"
BMTRS80_SOUND_MIN_MS=40 run soundmin 60 "audio_buffer_ms=20" '100 quit\n'
check_log soundmin "sound buffer 20 ms is too short on this Pi; using 40 ms" "audio_buffer_ms=20 is raised to the board's 40 ms"

# ---- LS-DOS 6.3.1 on the Model 4P ---------------------------------------------

LSDOS=${BMTRS80_LSDOS:-}
LSDOS_SHA=06a093c42bd5c10b431239d52c1beb1360cc41dd09fa3849ed19fbc0706f1f1d
if [ -z "$LSDOS" ]; then
    LSDOS=$HOME/.cache/bmtrs80/ld4-631.zip
    if [ ! -f "$LSDOS" ]; then
        mkdir -p "$(dirname "$LSDOS")"
        curl -sfL --connect-timeout 20 --max-time 60 -o "$LSDOS.part" https://tim-mann.org/trs80/ld4-631.zip && mv "$LSDOS.part" "$LSDOS"
    fi
fi
if [ "$LSDOS" != none ] && [ -f "$LSDOS" ]; then
    case $LSDOS in
    *.zip)
        if [ "$(shasum -a 256 "$LSDOS" | cut -d' ' -f1)" != "$LSDOS_SHA" ]; then
            fail lsdos "$LSDOS isn't the ld4-631.zip expected (SHA-256)"
            LSDOS=none
        else
            mkdir -p "$OUT/lsdos-disk"
            unzip -o -q "$LSDOS" ld4-631.dsk -d "$OUT/lsdos-disk"
            LSDOS=$OUT/lsdos-disk/ld4-631.dsk
        fi
        ;;
    esac
fi
if [ "$LSDOS" != none ] && [ -f "$LSDOS" ]; then
    echo "LS-DOS 6.3.1 (the Model 4P's free boot ROM)"
    # LS-DOS wants keys held longer than BASIC does; its dates end in 2011.
    for t in lsdos lsdoswrite; do
        mkdir -p "$OUT/$t/disks"
        cp "$LSDOS" "$OUT/$t/disks/ld4-631.dsk"
        chmod u+w "$OUT/$t/disks/ld4-631.dsk"
    done
    BMTRS80_SIM_TYPE_FRAMES=8 run lsdos 60 "" "400 text\n420 type 11/27/87\\\\n\n700 type \\\\n\n900 type DIR\\\\n\n1300 text\n1301 quit\n"
    check_log lsdos "ld4-631\.dsk in drive :0" "the LS-DOS disk on the card goes in drive :0"
    check_text lsdos "LS-DOS 06\.03\.01" "LS-DOS starts"
    check_text lsdos "Drive :0  LSDOS631" "DIR lists its disk"
    check_text lsdos "TED/CMD" "with its files"
    cp "$OUT/lsdoswrite/disks/ld4-631.dsk" "$OUT/lsdoswrite/before.dsk"
    BMTRS80_SIM_TYPE_FRAMES=8 run lsdoswrite 60 "" "420 type 11/27/87\\\\n\n700 type \\\\n\n900 type CREATE NEWFILE/DAT:0 (REC=1)\\\\n\n1600 type DIR\\\\n\n2100 text\n2101 quit\n"
    check_text lsdoswrite "NEWFILE/DAT" "CREATE writes a file, and DIR lists it"
    if ! cmp -s "$OUT/lsdoswrite/disks/ld4-631.dsk" "$OUT/lsdoswrite/before.dsk" \
       && grep -aq "NEWFILE" "$OUT/lsdoswrite/disks/ld4-631.dsk"; then
        pass "lsdoswrite: the disk image on the card was written"
    else
        fail lsdoswrite "the disk image wasn't written"
    fi
else
    echo "(LS-DOS 6.3.1 left out: no ld4-631.zip)"
fi

# ---- With Tandy's ROMs --------------------------------------------------------

if [ -n "${BMTRS80_ROMS:-}" ]; then
    REAL=$OUT/realroms
    mkdir -p "$REAL"
    python3 - "$BMTRS80_ROMS" "$REAL" <<'EOF'
import os, shutil, sys, zipfile
src, dst = sys.argv[1], sys.argv[2]
for name in os.listdir(src):
    path = os.path.join(src, name)
    if name in ('trs80l2.zip', 'trs80m3.zip'):
        with zipfile.ZipFile(path) as z:
            for member in z.namelist():
                if '/' not in member:
                    open(os.path.join(dst, member), 'wb').write(z.read(member))
    elif os.path.isfile(path) and not name.endswith('.zip'):
        shutil.copy(path, dst)
EOF
    echo "The Model I and III (the ROMs in $BMTRS80_ROMS)"
    # No disk in drive :0: BMTRS80 holds Break for the Model I as it starts,
    # and it goes to BASIC.
    run model1 60 "" "200 text\n$(key $ENTER 210)$(lines 350 'PRINT 6*7' '10 FOR I=1 TO 3:PRINT I*I;:NEXT' RUN)1200 text\n1201 quit\n" "$REAL"
    check_log model1 "made \./roms/level2\.rom" "level2.rom made from MAME's Level II chips"
    check_log model1 "TRS-80 Model I" "the Model I, as its ROM is there"
    check_text model1 "MEMORY SIZE" "Break held: Level II BASIC asks for the memory size"
    check_text model1 "RADIO SHACK LEVEL II BASIC" "BASIC starts"
    check_text model1 "^ 42" "PRINT 6*7"
    check_text model1 "^ 1  4  9" "a program typed in runs"
    mkdir -p "$OUT/model3"
    printf 'model = 3\nromfile3 = ./roms/model3.rom\nnofdc\n' > "$OUT/model3/bmtrs80.t8c"
    run model3 60 "" "200 text\n$(key $ENTER 210)$(key $ENTER 300)$(lines 420 'PRINT 6*7')800 text\n801 quit\n" "$REAL"
    check_log model3 "made \./roms/model3\.rom" "model3.rom made from MAME's Model III chips"
    check_text model3 "Cass\?" "the Model III asks about the cassette"
    check_text model3 "Model III Basic" "BASIC starts"
    check_text model3 "^ 42" "PRINT 6*7"
    # Each model at its real speed (BMTRS80_DEBUG_PC prints the menu's
    # speed each second). A Model 4 in its Model III mode ran at 200%
    # before platform.c's keep_timer_in_step(), and SDLTRS's whole
    # millisecond ticks made a 60 Hz one 4% fast before sdl_shim.c's
    # SDL_GetTicks().
    for m in 1 3 4 4P; do
        mkdir -p "$OUT/speed$m"
        printf 'model = %s\nromfile1 = ./roms/level2.rom\nromfile3 = ./roms/model3.rom\nromfile4p = ./roms/model4p.rom\nnofdc\n' $m > "$OUT/speed$m/bmtrs80.t8c"
        BMTRS80_DEBUG_PC=1 run speed$m 60 "" "600 quit\n" "$REAL"
        pc=$(grep "speed" "$OUT/speed$m/log.txt" | tail -1 | sed 's/.*speed \([0-9]*\)%.*/\1/')
        if [ -n "$pc" ] && [ "$pc" -ge 98 ] && [ "$pc" -le 102 ]; then
            pass "speed$m: the Model $m at ${pc}% of its speed"
        else
            fail speed$m "the Model $m at ${pc:-?}% of its speed"
        fi
    done
    # After a restart (Switch the TRS-80 Off and On: five down), and after
    # SDLTRS's own reset (Shift+F10, off and on), a Model 4 in its Model III
    # mode ran at 200%: platform.c's keep_to_real_time() keeps it to time.
    for t in restart f10; do
        mkdir -p "$OUT/speed$t"
        printf 'model = 4\nromfile3 = ./roms/model3.rom\nnofdc\n' > "$OUT/speed$t/bmtrs80.t8c"
    done
    BMTRS80_DEBUG_PC=1 run speedrestart 60 "" "$(key $F12 300)$(downs 5 310)$(key $ENTER 340)1000 quit\n" "$REAL"
    BMTRS80_DEBUG_PC=1 run speedf10 60 "" "300 key 0xe1 1\n$(key 0x43 302)306 key 0xe1 0\n1000 quit\n" "$REAL"
    # The same on a slower Pi, where a tick's work takes 20 ms (as on the
    # Pi 4): SDLTRS then didn't wait at all, and it ran as fast as it could.
    mkdir -p "$OUT/speedslow"
    printf 'model = 4\nromfile3 = ./roms/model3.rom\nnofdc\n' > "$OUT/speedslow/bmtrs80.t8c"
    BMTRS80_SIM_WORK_US=20000 BMTRS80_DEBUG_PC=1 run speedslow 60 "" "$(key $F12 300)$(downs 5 310)$(key $ENTER 340)1000 quit\n" "$REAL"
    for t in restart f10 slow; do
        pc=$(grep "speed [0-9]*% model" "$OUT/speed$t/log.txt" | tail -1 | sed 's/.*speed \([0-9]*\)%.*/\1/')
        if [ -n "$pc" ] && [ "$pc" -ge 98 ] && [ "$pc" -le 102 ]; then
            pass "speed$t: a Model 4 at ${pc}% after it"
        else
            fail speed$t "a Model 4 at ${pc:-?}% after it"
        fi
    done
    # Turbo is SDLTRS's to pace: faster.
    mkdir -p "$OUT/speedturbo"
    printf 'model = 3\nromfile3 = ./roms/model3.rom\nnofdc\nturbo\n' > "$OUT/speedturbo/bmtrs80.t8c"
    BMTRS80_DEBUG_PC=1 run speedturbo 60 "" "600 quit\n" "$REAL"
    pc=$(grep "speed [0-9]*% model" "$OUT/speedturbo/log.txt" | tail -1 | sed 's/.*speed \([0-9]*\)%.*/\1/')
    if [ -n "$pc" ] && [ "$pc" -ge 150 ]; then
        pass "speedturbo: turbo runs faster (${pc}%)"
    else
        fail speedturbo "turbo at ${pc:-?}%"
    fi
    # With its disk controller and no disk, a Model III asks "Diskette?":
    # BMTRS80 holds Break for it, and it asks about the cassette instead.
    mkdir -p "$OUT/model3fdc"
    printf 'model = 3\nromfile3 = ./roms/model3.rom\nfdc\n' > "$OUT/model3fdc/bmtrs80.t8c"
    run model3fdc 60 "" "200 text\n201 quit\n" "$REAL"
    check_text model3fdc "Cass\?" "no disk in drive :0: Break held, Cass?"
    # LDOS 5.3.1 (tools/get_ldos.sh, as on the SD card): each model's DOS
    # goes in drive :0 by itself, and starts.
    if "$ROOT/tools/get_ldos.sh" "$OUT/ldos-card" 2>/dev/null; then
        for m in 1 3; do
            mkdir -p "$OUT/ldos$m/disks"
            cp "$OUT/ldos-card/disks/"*.dsk "$OUT/ldos$m/disks/"
            printf 'model = %s\nromfile1 = ./roms/level2.rom\nromfile3 = ./roms/model3.rom\ndiskdir = ./disks/\n' $m > "$OUT/ldos$m/bmtrs80.t8c"
            run ldos$m 60 "" "500 text\n501 quit\n" "$REAL"
        done
        check_log ldos1 "ld1-531\.dsk in drive :0" "the Model I gets LDOS 5.3.1 for the Model I"
        check_text ldos1 "L D O S - THE LOGICAL DISK OPERATING SYSTEM - VER 5\.3\.1" "and starts it"
        check_log ldos3 "ld3-531\.dsk in drive :0" "the Model III gets LDOS 5.3.1 for the Model III"
        check_text ldos3 "L D O S - The Logical Disk Operating System - Ver 5\.3\.1" "and starts it"
        # Disks, Start in BASIC (four down): drive :0 emptied, the Model I
        # goes to BASIC; with auto_dos=0 no DOS goes in at all.
        mkdir -p "$OUT/basic1/disks" "$OUT/nodos1/disks"
        cp "$OUT/ldos-card/disks/"*.dsk "$OUT/basic1/disks/"
        cp "$OUT/ldos-card/disks/"*.dsk "$OUT/nodos1/disks/"
        for t in basic1 nodos1; do
            printf 'model = 1\nromfile1 = ./roms/level2.rom\ndiskdir = ./disks/\n' > "$OUT/$t/bmtrs80.t8c"
        done
        run basic1 60 "" "$(key $F12 300)$(key $ENTER 320)$(downs 4 330)$(key $ENTER 350)500 text\n501 quit\n" "$REAL"
        check_log basic1 "starting in BASIC" "Disks, Start in BASIC"
        check_text basic1 "MEMORY SIZE" "the Model I goes to BASIC"
        run nodos1 60 "auto_dos=0" "400 text\n401 quit\n" "$REAL"
        if grep -q "in drive :0" "$OUT/nodos1/log.txt"; then
            fail nodos1 "auto_dos=0 still put a DOS in drive :0"
        else
            pass "nodos1: auto_dos=0 puts no DOS in drive :0"
        fi
        check_text nodos1 "MEMORY SIZE" "and the Model I goes to BASIC"
    else
        echo "(LDOS 5.3.1 left out: it couldn't be fetched)"
    fi
else
    echo "(Set BMTRS80_ROMS to a folder with MAME's trs80l2.zip and trs80m3.zip to test the Model I and III too.)"
fi

echo
if [ $FAILED -eq 0 ]; then
    echo "All tests passed."
else
    echo "$FAILED test(s) failed."
fi
exit $((FAILED > 0))
