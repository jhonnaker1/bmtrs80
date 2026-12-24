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
# Menu, Video (ten down), Show Disk Lights (four down): off.
run settings 60 "" "$(key $F12 100)$(downs 10 110)$(key $ENTER 155)$(downs 4 162)$(key $ENTER 190)$(key $F12 200)220 quit\n"
check_cfg settings bmtrs80.cfg "^disk_activity=0" "Video > Show Disk Lights saved to bmtrs80.cfg"
# Menu, Joystick (nine down), Joystick, two down from USB Gamepad 1.
run joystick 60 "" "$(key $F12 100)$(downs 9 110)$(key $ENTER 150)$(key $ENTER 160)$(downs 2 170)$(key $ENTER 180)$(key $F12 190)210 quit\n"
check_cfg joystick bmtrs80.cfg "^joystick=gpio1" "the joystick set to GPIO Joystick 1"
# Menu, Machine (six down), Model, two up from the 4P: the Model III, kept
# in bmtrs80.t8c.
run model 60 "" "$(key $F12 100)$(downs 6 110)$(key $ENTER 140)$(key $ENTER 150)$(key $UP 160)$(key $UP 164)$(key $ENTER 170)$(key $F12 190)300 text\n301 quit\n"
check_log model "BMTRS80: Model III" "the menu makes it a Model III"
check_cfg model bmtrs80.t8c "^model[[:space:]]*= 3" "kept in bmtrs80.t8c"

echo "Wi-Fi settings changed in the menu keep the Wi-Fi key"
# Menu, Network (twelve down), Wi-Fi Country (four down): GB. wifi NAME PSK
wifi() {
    mkdir -p "$OUT/$1"
    printf 'country=US\n\nnetwork={\n\tssid="Home"\n\tpsk=%s\n\tkey_mgmt=WPA-PSK\n}\n' "$2" > "$OUT/$1/wpa_supplicant.conf"
    run "$1" 60 "" "$(key $F12 100)$(downs 12 110)$(key $ENTER 160)$(downs 4 170)$(key $ENTER 195)$(key 0x2a 200)$(key 0x2a 205)210 type GB\n$(key $ENTER 230)260 quit\n"
    check_cfg "$1" wpa_supplicant.conf "^country=GB" "the country changed"
    if grep -qF "psk=$2" "$OUT/$1/wpa_supplicant.conf"; then
        pass "$1: $3"
    else
        fail "$1" "the key was spoiled (see out/$1/wpa_supplicant.conf)"
    fi
}
# As wpa_passphrase writes it, not in quotes.
wifi wifikey 0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef "a key of 64 hex digits kept"
wifi wifiquote '"pass"word1"' "a password with a quote in it kept"

echo "Screen captures (Shift+F12, and the web UI's)"
# is_capture NAME CAPTURE SHOT...: the PNG in screencaptures/ is the picture of
# one of the screenshots (which have 5, 6 and 5 bits of each colour)
is_capture() {
    local name=$1 capture=$2 shot shots=()
    shift 2
    for shot in "$@"; do shots+=("$OUT/$name/$shot.ppm"); done
    set -- "$name" "$capture"
    if python3 - "$OUT/$1/screencaptures/$2.png" "${shots[@]}" <<'PY'
import struct, sys, zlib
def png(path):
    d = open(path, 'rb').read()
    assert d[:8] == b'\x89PNG\r\n\x1a\n'
    at, chunks = 8, {}
    while at < len(d):
        n, kind = struct.unpack('>I4s', d[at:at + 8])
        body = d[at + 8:at + 8 + n]
        assert struct.unpack('>I', d[at + 8 + n:at + 12 + n])[0] == zlib.crc32(kind + body)
        chunks[kind] = body
        at += 12 + n
    assert kind == b'IEND'
    w, h, bits, mode = struct.unpack('>IIBB', chunks[b'IHDR'][:10])
    raw, size = zlib.decompress(chunks[b'IDAT']), {2: 3, 3: 1}[mode]
    assert bits == 8 and len(raw) == h * (w * size + 1)
    out = b''
    for y in range(h):
        line = raw[y * (w * size + 1):(y + 1) * (w * size + 1)]
        assert line[0] == 0
        out += line[1:]
    if mode == 3:
        pal = chunks[b'PLTE']
        out = b''.join(pal[i * 3:i * 3 + 3] for i in out)
    return w, h, out
w, h, picture = png(sys.argv[1])
masks = (0xf8, 0xfc, 0xf8)
def is_shot(path):
    _, size, _, frame = open(path, 'rb').read().split(b'\n', 3)
    top = w * (h * 9 // 10) * 3  # without the last lines, where messages are
    return size == b'%d %d' % (w, h) and len(frame) == len(picture) and all(
        (a ^ b) & masks[i % 3] == 0
        for i, (a, b) in enumerate(zip(picture[:top], frame[:top])))
assert any(is_shot(path) for path in sys.argv[2:])
PY
    then
        pass "$1: $2.png is the TRS-80's picture"
    else
        fail "$1" "$2.png isn't the TRS-80's picture"
    fi
}

mkdir -p "$OUT/capture/screencaptures"
echo other > "$OUT/capture/screencaptures/000007-other.png"
run capture 60 "disk_activity=0" "200 key 0xe1 1\n202 key $F12 1\n202 shot a.ppm\n203 shot b.ppm\n204 shot c.ppm\n204 key $F12 0\n206 key 0xe1 0\n300 capture\n300 capture-result\n300 capture\n320 capture-result\n$(key $F12 330)350 shot menu.ppm\n351 capture\n360 capture-result\n$(key $ESC 370)400 quit\n"
check_log capture "screencaptures/000008-model4p\.png" "Shift+F12: numbered after the highest there"
check_log capture "capture result: pending" "the web UI waits for the file"
check_log capture "capture: busy" "one web UI request at a time"
check_log capture "capture result: saved 000009-model4p\.png" "the web UI gets the name"
check_log capture "capture result: failed" "none while the menu is open"
is_capture capture 000008-model4p a b c
if [ "$(cat "$OUT/capture/screencaptures/000007-other.png")" = other ]; then
    pass "capture: files there are left alone"
else
    fail capture "a file there was overwritten"
fi
mkdir -p "$OUT/capturefail"
touch "$OUT/capturefail/screencaptures"
run capturefail 60 "" '200 capture\n200 capture-result timeout\n210 capture\n230 capture-result\n240 quit\n'
check_log capturefail "capture result: timed out" "the web UI can give up"
check_log capturefail "capture result: failed" "and hears of a failure"

# job FRAME JOB...: a web UI request, and its answer ten frames later
job() { printf '%d job %s\\n%d job-result\\n' "$1" "$2" $(($1 + 10)); }
check_nolog() {
    if grep -Eq "$2" "$OUT/$1/log.txt"; then
        fail "$1" "$3 (see out/$1/log.txt)"
    else
        pass "$1: $3"
    fi
}
# not_in_file NAME FILE REGEX MESSAGE: the opposite of check_cfg
not_in_file() {
    if grep -Eq "$3" "$OUT/$1/$2" 2>/dev/null; then
        fail "$1" "$4 (it is in out/$1/$2)"
    else
        pass "$1: $4"
    fi
}

echo "Disks from the web UI"
mkdir -p "$OUT/media/disks" "$OUT/media/cassettes"
# Two JV1 images (35 tracks of ten sectors).
dd if=/dev/zero of="$OUT/media/disks/a.dsk" bs=2560 count=35 2>/dev/null
cp "$OUT/media/disks/a.dsk" "$OUT/media/disks/b.dsk"
printf 'cassette' > "$OUT/media/cassettes/t.cas"
# The same file in capitals, as FAT has it; Linux needs one of that name.
[ -e "$OUT/media/disks/A.DSK" ] || cp "$OUT/media/disks/a.dsk" "$OUT/media/disks/A.DSK"
run media 60 "" "$(job 100 'insert d0 | ./disks/a.dsk')$(job 120 'insert d1 | ./disks/b.dsk')$(job 140 'insert d2 | ./disks/A.DSK')$(job 160 'insert d2 | ./cassettes/t.cas')$(job 180 'insert d2 | ./disks/none.dsk')$(job 200 'insert d9 | ./disks/a.dsk')$(job 220 'insert cas | ./cassettes/t.cas')$(job 240 media)$(job 260 'eject d1')$(job 280 'eject d1')$(key $F12 300)$(job 320 media)$(job 340 'eject d0')360 text\n400 quit\n"
check_log media '"id":"d0","name":"Drive :0","kind":"floppy","inserted":true,"image":"[^"]*disks/a\.dsk"' "a disk in drive :0"
check_log media '"id":"d1","name":"Drive :1","kind":"floppy","inserted":true,"image":"[^"]*disks/b\.dsk"' "another in drive :1"
check_log media '"id":"cas","name":"Cassette","kind":"cas","inserted":true,"image":"[^"]*t\.cas"' "and a cassette"
check_log media "job result: 409 It is already in Drive :0" "not one image in two drives"
check_log media "job result: 409 Not an image for that drive" "nor a cassette in a disk drive"
check_log media "job result: 409 The file can't be read" "nor a file that isn't there"
check_log media "job result: 409 There is nothing in it" "an empty drive has nothing to eject"

echo "Profiles"
mkdir -p "$OUT/profile/disks"
cp "$OUT/media/disks/a.dsk" "$OUT/media/disks/b.dsk" "$OUT/profile/disks/"
printf 'model = 4P\ndiskdir = ./disks/\ndisk0 = ./disks/a.dsk\n' > "$OUT/profile/bmtrs80.t8c"
printf 'palette=1\nvolume=80\n' > "$OUT/profile/bmtrs80.cfg"
run profile 60 "" "$(job 100 'create Work 3.1!')$(job 120 profiles)$(job 140 'delete work-3-1')$(job 160 'rename work-3-1 | My "TRS"')$(job 180 'rename main | Other')$(job 200 'switch work-3-1')$(job 220 'switch nothere')$(job 240 profiles)$(job 260 'switch main')400 quit\n"
check_log profile '"running":"work-3-1".*"id":"main","name":"Main","machine":"[^"]*4P".*"drive":":0","image":"a\.dsk".*"name":"Work 3\.1!"' "a new profile runs, and is listed with Main"
check_log profile '"name":"My \\"TRS\\""' "renamed"
check_log profile "job result: 409 The running profile can't be deleted" "the running one can't be deleted"
check_log profile "job result: 409 Main keeps its name" "nor Main renamed"
check_log profile "job result: 409 There is no such profile" "one that isn't there"
check_log profile "is already running" "nor the running one switched to"
check_log profile "job result: 202" "a switch is answered"
check_log profile "reboot requested" "and reboots"
check_cfg profile bmtrs80.cfg "^volume=80" "the shared settings stay where they were"
check_cfg profile profiles/active.txt "^profile=main$" "the one to start with"
check_cfg profile profiles/work-3-1/bmtrs80.t8c "^disk0[[:space:]]*= .*disks/a\.dsk" "it starts as a copy of the running one"
check_cfg profile profiles/work-3-1/bmtrs80.cfg "^palette=1" "with the settings a profile has of its own"
not_in_file profile profiles/work-3-1/bmtrs80.cfg "volume" "without the shared ones"
# The next boots: the other profile, then one that can't be read.
echo "profile=work-3-1" > "$OUT/profile/profiles/active.txt"
printf 'model = 4P\ndiskdir = ./disks/\ndisk1 = ./disks/b.dsk\n' > "$OUT/profile/profiles/work-3-1/bmtrs80.t8c"
run profile 60 "" "$(job 100 'delete work-3-1')$(job 120 media)150 quit\n"
check_log profile 'BMTRS80: profile My "TRS"' "it starts at the next boot"
check_log profile '"id":"d1"[^}]*"inserted":true,"image":"[^"]*b\.dsk"' "with its own disks"
echo "profile=gone" > "$OUT/profile/profiles/active.txt"
run profile 60 "" "$(job 100 profiles)$(job 120 'delete work-3-1')$(job 140 profiles)160 quit\n"
check_log profile "Profile gone can't be read: started Main" "one that can't be read: Main"
check_log profile '"running":"main","message":"Profile gone' "and the web UI says so"
if [ -e "$OUT/profile/profiles/work-3-1" ]; then
    fail profile "the deleted profile is still there"
else
    pass "profile: one deleted, with its folder"
fi
# Menu, Profiles (seven down), New (one down), a name.
run profilemenu 60 "" "$(key $F12 100)$(downs 7 110)145 shot main.ppm\n$(key $ENTER 150)$(key $DOWN 160)165 shot menu.ppm\n$(key $ENTER 170)180 type Mine\n$(key $ENTER 210)225 shot made.ppm\n240 quit\n"
check_cfg profilemenu profiles/mine/profile.txt "^name=Mine$" "New Profile in the menu"
check_log profilemenu "BMTRS80: new profile Mine" "the TRS-80 runs as it"
# One for each model that has a ROM: with none, the Model 4P alone.
mkdir -p "$OUT/models/disks"
cp "$OUT/media/disks/a.dsk" "$OUT/media/disks/b.dsk" "$OUT/models/disks/"
printf 'model = 4P\ndiskdir = ./disks/\ndisk0 = ./disks/a.dsk\ndisk1 = ./disks/b.dsk\n' > "$OUT/models/bmtrs80.t8c"
run models 60 "" "$(job 100 models)$(job 120 models)$(job 140 profiles)160 quit\n"
check_log models "job result: 200 1 new profile" "one for each model with a ROM"
check_log models "has a profile already" "once"
check_cfg models profiles/model-4p/profile.txt "^name=.*4P$" "named after the model"
check_cfg models profiles/model-4p/bmtrs80.t8c "^model[[:space:]]*= 4P" "of that model"
check_cfg models profiles/model-4p/bmtrs80.t8c "^diskdir" "with the running one's settings"
not_in_file models profiles/model-4p/bmtrs80.t8c "^disk[0-7][[:space:]]*= *[^[:space:]]" "but empty drives"
check_cfg models bmtrs80.t8c "^disk0[[:space:]]*= .*a\.dsk" "and Main keeps its disks"
echo "profile=model-4p" > "$OUT/models/profiles/active.txt"
cp "$OUT/media/disks/a.dsk" "$OUT/models/disks/ld4-631.dsk"
run models 60 "" "$(job 100 media)150 quit\n"
check_log models '"id":"d0"[^}]*"image":"[^"]*ld4-631\.dsk"' "it starts with its own DOS"

echo "The video mode (Video, Mode)"
# Menu, Video (ten down), Mode (one down).
modemenu() { printf '%s' "$(key $F12 100)$(downs 10 110)$(key $ENTER 155)$(downs 1 162)$(key $ENTER 170)"; }
card() { mkdir -p "$OUT/$1"; cp "$ROOT/sdcard/config.txt" "$ROOT/sdcard/video.txt" "$OUT/$1/"; }
card mode
BMTRS80_DISPLAY=config run mode 60 "" "$(modemenu)$(downs 1 180)188 shot list.ppm\n$(key $ENTER 190)200 shot ask.ppm\n$(key $ENTER 210)300 quit\n"
check_cfg mode video.txt "^hdmi_mode=16$" "1080p in video.txt"
check_cfg mode video.txt "^hdmi_mode:1=16$" "for the Pi 4's second port too"
check_cfg mode video.txt "^sdtv_mode=0$" "composite left at NTSC"
if cmp -s "$ROOT/sdcard/config.txt" "$OUT/mode/config.txt"; then
    pass "mode: config.txt is left alone"
else
    fail mode "config.txt changed"
fi
card composite
BMTRS80_DISPLAY=composite run composite 60 "" "$(modemenu)$(downs 3 180)$(key $ENTER 200)$(key $ESC 220)250 quit\n"
check_cfg composite video.txt "^sdtv_mode=2$" "composite PAL"
check_cfg composite video.txt "^enable_tvout=1$" "switched on for the Pi 4 B"
check_cfg composite video.txt "^hdmi_mode=4$" "HDMI left at 720p"
# From composite back to 720p: the card's own video.txt again.
card mode720
echo "hdmi_mode=99" > "$OUT/mode720/video.txt"
BMTRS80_DISPLAY=composite BMTRS80_DISPLAY_SIZE=720x480 run mode720 60 "" "$(modemenu)$(key $UP 180)$(key $UP 184)$(key $ENTER 200)$(key $ESC 220)250 quit\n"
if cmp -s "$ROOT/sdcard/video.txt" "$OUT/mode720/video.txt"; then
    pass "mode720: 720p is what the card comes with"
else
    fail mode720 "the menu's 720p isn't sdcard/video.txt"
fi
# A config.txt from before video.txt.
mkdir -p "$OUT/oldconfig"
git -C "$ROOT" show v0.1.0:sdcard/config.txt > "$OUT/oldconfig/config.txt" 2>/dev/null ||
    printf 'disable_overscan=1\nhdmi_group=1\nhdmi_mode=4\n[pi4]\nhdmi_group:1=1\nhdmi_mode:1=4\n[all]\n#hdmi_safe=1\nsdtv_mode=0\ngpu_mem=128\n' > "$OUT/oldconfig/config.txt"
echo "# mine" >> "$OUT/oldconfig/config.txt"
cp "$OUT/oldconfig/config.txt" "$OUT/oldconfig-before.txt"
BMTRS80_DISPLAY=config run oldconfig 60 "" "$(modemenu)$(key $UP 180)$(key $ENTER 184)$(downs 1 190)$(key $ENTER 200)$(key $ESC 220)250 quit\n"
check_cfg oldconfig config.txt "^include video\.txt" "an older config.txt includes video.txt"
not_in_file oldconfig config.txt "^(hdmi_mode|hdmi_group|sdtv_mode)" "and no longer sets the mode"
check_cfg oldconfig config.txt "^# mine$" "the rest of it is kept"
check_cfg oldconfig video.txt "^hdmi_mode=16$" "the mode is in video.txt"
if cmp -s "$OUT/oldconfig-before.txt" "$OUT/oldconfig/config.txt.bak"; then
    pass "oldconfig: kept as config.txt.bak"
else
    fail oldconfig "config.txt.bak isn't the old config.txt"
fi

echo "The clock and Sync Time Now in the Network menu"
# Menu, Network (twelve down), Sync Time Now (eight down).
BMTRS80_IP=192.0.2.1 run clock 60 "" "$(key $F12 100)$(downs 12 110)$(key $ENTER 165)$(downs 8 175)215 shot unset.ppm\n$(key $ENTER 220)250 shot syncing.ppm\n350 shot set.ppm\n$(key $ENTER 360)390 shot again.ppm\n490 shot done.ppm\n500 quit\n"
check_log clock "clock sync asked for" "Sync Time Now asks for the time"
differ clock unset syncing
differ clock syncing set
differ clock set again
same clock set done
check_nolog clock "reboot requested" "nothing else is chosen"
run clockoff 60 "" "$(key $F12 100)$(downs 12 110)$(key $ENTER 165)$(downs 8 175)$(key $ENTER 215)240 shot off.ppm\n250 quit\n"
check_nolog clockoff "clock sync asked for" "not without a network"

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

echo "The updater (tools/update/test/run_tests.py tests more of it)"
# A card with version 0.0.1's files, one of them changed by the user, and a
# zip with version 99.0.0's.
mkdir -p "$OUT/update/disks" "$OUT/update-new/disks" "$OUT/update-old"
echo "old kernel" > "$OUT/update/kernel_2712.img"
echo "old readme" > "$OUT/update/README.txt"
echo "disable_overscan=1" > "$OUT/update/config.txt"
: > "$OUT/update/disks/a.dsk"
: > "$OUT/update-history.txt"
gen() { python3 "$ROOT/tools/update/gen_update_manifest.py" "$@" --history "$OUT/update-history.txt" > /dev/null; }
cp "$OUT/update"/*.img "$OUT/update"/*.txt "$OUT/update-old/"
gen release --stage "$OUT/update-old" --version v0.0.1 --update-history
echo "gpu_mem=64" >> "$OUT/update/config.txt"
echo "new kernel" > "$OUT/update-new/kernel_2712.img"
echo "new readme" > "$OUT/update-new/README.txt"
echo "disable_overscan=0" > "$OUT/update-new/config.txt"
echo "disks go here" > "$OUT/update-new/disks/README.txt"
gen package --stage "$OUT/update-new" --version v99.0.0 --out "$OUT/update/bmtrs80-update.zip"
PGDN=0x4e
# Not now (one up from the last row): the TRS-80 starts, nothing changes.
run update 60 "" "100 shot list.ppm\n110 job insert d0 | disks/a.dsk\n150 job-result\n152 job media\n156 job-result\n$(key $PGDN 160)170 shot end.ppm\n$(key $UP 175)$(key $ENTER 185)500 text\n501 quit\n"
check_log update "update: /bmtrs80-update\.zip found" "a waiting update is found"
check_log update "view 640x480" "its screen"
check_log update "job result: 409" "no disks from the web UI on it"
check_log update "job result: 200" "but the list of drives"
check_log update "TRS-80 Model 4P" "Not Now starts the TRS-80"
if [ -e "$OUT/update/bmtrs80-update.zip" ]; then
    pass "update: the zip stays for next time"
else
    fail update "the zip has gone after Not Now"
fi
check_cfg update kernel_2712.img "^old kernel" "Not Now changes nothing"
# Update now (another one up), and yes.
run update 60 "" "$(key $PGDN 100)$(key $UP 110)$(key $UP 120)$(key $ENTER 130)150 shot sure.ppm\n$(key $ENTER 160)300 shot done.ppm\n$(key $ENTER 310)700 quit\n"
check_log update "[Rr]eboot" "then it reboots"
check_cfg update kernel_2712.img "^new kernel" "the new kernel"
check_cfg update README.txt "^new readme" "and files"
check_cfg update disks/README.txt "disks go here" "and a new one"
check_cfg update config.txt "^gpu_mem=64" "a changed file is kept"
check_cfg update backup/kernel/vdev/kernel_2712.img "^old kernel" "the old kernel is backed up"
if [ -e "$OUT/update/bmtrs80-update.zip" ] || [ -e "$OUT/update/update_tmp" ]; then
    fail update "the zip or update_tmp is still there"
else
    pass "update: the zip and its working files are gone"
fi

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
