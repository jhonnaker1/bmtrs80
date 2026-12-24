# BMTRS80 User Guide

BMTRS80 turns a Raspberry Pi into a Radio Shack TRS-80: a Model I, Model
III, Model 4 or Model 4P. It runs the SDLTRS emulator on the bare hardware,
so it starts in a couple of seconds and can be switched off at any time.

## The SD card

| File or folder   | What it is                                                  |
|------------------|-------------------------------------------------------------|
| `kernel8-rpi4.img`, `kernel_2712.img`, `kernel8-32.img`, `kernel7.img`, `kernel.img` | BMTRS80 for the Pi 4 and Pi 400, the Pi 5, 500 and 500+, the Pi 3 and Zero 2 W, the Pi 2, and the Pi Zero and Zero W |
| `bootcode.bin`, `start.elf`, `fixup.dat`, `start4.elf`, `fixup4.dat`, `armstub8-rpi4.bin`, `*.dtb`, `overlays/` | Raspberry Pi firmware |
| `config.txt`     | Raspberry Pi firmware settings                              |
| `video.txt`      | The display mode, which `config.txt` includes (written by Video, Mode) |
| `cmdline.txt`    | BMTRS80's options (see Options)                             |
| `bmtrs80.cfg`    | Settings changed in BMTRS80's menu (written by BMTRS80)     |
| `bmtrs80.t8c`    | SDLTRS's settings: the model, the disks, the ROM files and the rest (written the first time, and by Keep These Settings or SDLTRS's menu) |
| `roms/`          | The TRS-80's ROMs: yours (see The ROMs)                     |
| `disks/`         | Floppy disk images                                          |
| `programs/`      | Programs (`.cmd`)                                           |
| `cassettes/`     | Cassette images                                             |
| `harddisks/`     | Hard disk images                                            |
| `states/`        | Saved states                                                |
| `printer/`       | What the TRS-80 prints                                      |
| `screencaptures/` | Screen captures (made with the first one)                  |
| `profiles/`      | Your profiles' settings (see Profiles)                      |
| `bmtrs80-manifest.txt` | What each release's files are, for the updater (see [UPDATER.md](UPDATER.md)) |
| `backup/`        | What the updater replaced                                   |
| `firmware/`      | Wi-Fi firmware                                              |
| `licenses/`      | The licences of the software in BMTRS80                     |

SDLTRS writes to a disk image as the TRS-80 writes to the disk, and
BMTRS80 pushes everything out to the card every second, so the Pi can be
switched off at any time (give it a few seconds after saving).

## The ROMs

The Model I, III and 4 start from Tandy's ROMs, with Microsoft's BASIC in
them. They are copyrighted, so they aren't on the card. Copy yours to the
`roms` folder; [ROMS.txt](ROMS.txt) (also `roms/README.txt` on the card)
says which files. MAME's `trs80l2` and `trs80m3` sets work as they are,
unzipped: BMTRS80 puts their chips together into SDLTRS's `level2.rom`
and `model3.rom` when it starts.

A model without its ROM starts SDLTRS's stand-in, which says so.

The Model 4P needs no ROM file: SDLTRS has a free boot ROM for it, written
by Peter Cervasio for xtrs, which starts LS-DOS 6.3.1 from the disk in
drive :0.

The first time BMTRS80 starts, it is a Model I if `level2.rom` is there,
and otherwise a Model 4P.

## Disk operating systems

Each model starts its own DOS by itself. When drive :0 is empty, or holds
another model's DOS after *Machine*, *Model*, BMTRS80 puts the model's DOS
in it from the `disks` folder:

| Model     | DOS in drive :0 |
|-----------|-----------------|
| Model I   | LDOS 5.3.1 for the Model I (`ld1-531.dsk`, on the card) |
| Model III | LDOS 5.3.1 for the Model III (`ld3-531.dsk`, on the card) |
| Model 4   | LDOS 5.3.1 for the Model III (`ld3-531.dsk`), in the Model 4's Model III mode |
| Model 4P  | LS-DOS 6.3.1 (`ld4-631.dsk`) |

Roy Soltoff and William Schroeder let anyone redistribute LDOS and LS-DOS
([Tim Mann's site](https://tim-mann.org/misosys.html)). LS-DOS 6.3.1 isn't
on the card, as its disk also has Microsoft's Model 4 BASIC: get the
"Model 4 disk image" (`ld4-631.zip`) there and unzip `ld4-631.dsk` into
the `disks` folder.

To start in BASIC instead, choose *Disks*, *Start in BASIC*: drive :0 is
emptied and the Model I, III or 4 starts again in BASIC (switching it off
and on keeps it there; a reboot or a new model puts the DOS back). To
never have a DOS put in, turn *Disks*, *Put the Model's DOS in Drive :0*
off (`auto_dos=0`). The 4P has no BASIC in its ROM.

Their dates end in 2011: type a date before 2012 when LS-DOS asks (LDOS
takes the Pi's clock and shows 2026 as 1926). Without a DOS for the model,
the Model I, III and 4 go to BASIC (BMTRS80 holds Break as they start).

Most TRS-80 software, games included, is for the Model I and III, and the
Model 4 runs it in its Model III mode, under LDOS. LS-DOS 6 can't read
those disks (it says `[No Disk]`): for Model 4 software, put `ld4-631.dsk`
in the Model 4's drive :0, or use the 4P. The 4P runs only Model 4
software here (a Model III disk needs Tandy's `MODELA/III` on it).

## Models

*Machine*, *Model* in the menu switches between the Model I, III, 4 and
4P; the TRS-80 starts afresh as the new model. *Keep These Settings* saves
the model (and the disks, and everything else SDLTRS knows) in
`bmtrs80.t8c` for the next boot.

- **Model I**: Level II BASIC, 64x16 characters, with its Expansion
  Interface's disk controller. With no disk in drive :0, a Model I waits
  for one with a blank screen unless Break is held as it starts: BMTRS80
  holds it for it, and it goes to BASIC (press Enter at *MEMORY SIZE?*).
- **Model III**: its BASIC, or a disk in drive :0. With no disk there it
  would ask *Diskette?* and wait; BMTRS80 holds Break for it, as for the
  Model I, and it asks *Cass?* (Enter is fine), then *Memory Size?*.
- **Model 4**: starts from the Model III's ROM, as a real one does, and
  runs Model III software or the Model 4's own (LS-DOS 6, 80x24
  characters).
- **Model 4P**: the boot ROM starts the disk in drive :0.

SDLTRS's menu (F7, or *SDLTRS's Menu* in BMTRS80's) has the rest: the
memory, the clones (the EACA Video Genie, Genie III and others, the LNW80,
the CP-500...), the hi-res graphics boards, the character sets, the
colours, hard disks and more.

## Disks

*Disks* in the menu has the four floppy drives, :0 to :3: *Insert a
Disk...* and choose an image: JV1, JV3 or DMK, named `.dsk` or `.dmk`. The
TRS-80 starts from the disk in drive :0 (switch it off and on, or press
F10, after putting one in). Hard disk images (`.hdv`) are in SDLTRS's menu
(F7).

A disk image that is read only on the card is a write protected disk.

## Programs and cassettes

*Programs and Cassettes*: *Run a Program (.cmd)* loads a TRS-80 program
into memory and runs it, without a disk. *Insert a Cassette* puts a
cassette image (`.cas`, `.cpt` or `.wav`) in the recorder, for the TRS-80
to `CLOAD` (or `SYSTEM`) from.

## USB sticks

Disk images, programs and cassettes can also be on USB sticks (FAT32, FAT16
or exFAT, up to three). While one is plugged in, the card's top folder in the
menu's file browser has a folder for it: **USB:** for the first stick
plugged in, then **USB2:** and **USB3:**. Go into it to choose a file on
the stick; **..** at its top goes back to the card. A stick plugged in
while the browser shows the card's top folder appears once the folder is
opened again.

A program is read into memory when it is run, so it stays there when the
stick is pulled out. Pulling a stick out takes the disks loaded from it
out of their drives.

## Saved states

*Save State* keeps the whole machine (its memory, chips and CPU, and the
names of the disks in its drives) in one of ten slots, in the card's
`states` folder; *Load State* brings it back exactly as it was.

## Screen captures

**Shift+F12** saves the TRS-80's picture as a PNG file in the card's
`screencaptures` folder: `000001-model4p.png`, `000002-model4p.png` and so
on. It is the picture as SDLTRS draws it, in the monitor's colour, without
the menu, messages or the CRT effect. The web UI takes them
too, and shows and downloads them.

## Profiles

A profile is a TRS-80 of its own: its model, SDLTRS's settings, the disks
in its drives, its joystick, its monitor and whether its DOS goes in drive
:0. The display, sound and network settings are the same in all of them.
BMTRS80 starts with one, **Main**, whose settings are `bmtrs80.t8c` and
`bmtrs80.cfg` in the root of the card.

*Profiles* in the menu has:

- **Switch to**: reboots into another profile. The disks in the drives and
  the model go with a profile once *Machine*, *Keep These Settings* has
  saved them; the menu says so before it switches.
- **New**: a copy of the one running, with a name of its own.
- **New for Each Model**: a profile for each of the Model I, III, 4 and 4P
  that has its ROM (the 4P needs none) and no profile yet, so changing
  models doesn't disturb your settings. They have the settings of the one
  running, but empty drives, so each starts its own DOS.
- **Rename** and **Delete**: Main can't be renamed or deleted, nor the
  profile running deleted. Deleting one leaves the disk images alone.

Each is a folder in `profiles`, with its own `bmtrs80.t8c` and
`bmtrs80.cfg`. BMTRS80 starts with the profile it last switched to.

## The menu

**F12** (or a gamepad's Home, or Select and Start together) opens the menu,
and the TRS-80 stops while it's open. The arrow keys (or the D-pad) move,
**Enter** (or A) chooses, **Esc** (or B) goes back, and F12 again closes it.

| Item          | What it has |
|---------------|-------------|
| Disks         | Drives :0 to :3: insert, eject; Start in BASIC; whether the model's DOS goes in drive :0 |
| Programs and Cassettes | Run a program, insert or take out a cassette |
| Save State, Load State | Ten slots |
| Reset         | The reset button |
| Switch the TRS-80 Off and On | Starting it afresh |
| Machine       | The model, its ROM, turbo, SDLTRS's menu, Keep These Settings |
| Profiles      | Switch, make, rename and delete profiles |
| SDLTRS's Menu | SDLTRS's own menu (F7) |
| Joystick      | What the TRS-80's joystick is |
| Video         | Screen size, the display's mode, CRT effect, smooth scaling, disk lights, the monitor's colour |
| Sound         | Volume, HDMI or the headphone jack |
| Network       | Ethernet or Wi-Fi, the web UI, the time zone and Sync Time Now |
| About         | Versions, the machine, the display, how fast the emulation runs |

The menu's last line shows how fast the emulation runs, as a percentage of
the real machine's speed. Under 100% the Pi can't keep up. *Turbo* runs it
as fast as the Pi can.

BMTRS80's settings are kept in `bmtrs80.cfg`, SDLTRS's in `bmtrs80.t8c`
(in the profile's folder, for a profile other than Main).

## Keyboard

The keys are SDLTRS's: the TRS-80's keys are where an American keyboard
has them, letters, digits and symbols typed as they are.

| Key           | On the TRS-80                                            |
|---------------|----------------------------------------------------------|
| Esc           | Break                                                    |
| Home, Delete  | Clear                                                    |
| Arrow keys    | The arrow keys                                           |
| Insert        | _ (underscore)                                           |
| F1 to F3      | The Model III and 4's F1 to F3; on a Model I, F1 to F4 are _ \ ] ^ |
| Left Ctrl     | Ctrl (Model 4), Clear (Model III)                        |
| Numeric keypad | The joystick (8 up, 2 down, 4 left, 6 right, 0 fire)    |
| F7            | SDLTRS's menu                                            |
| F10           | The reset button; Shift+F10 switches it off and on       |
| F11           | SDLTRS's list of its keys                                |
| F12           | BMTRS80's menu; Shift+F12 saves a screen capture         |

F8 and F9 (SDLTRS's quit and full screen) do nothing on the Pi. The power
key (a Pi 400's Fn+F10) shuts down.

## Joystick

SDLTRS emulates an Alpha Products joystick. *Joystick* in the menu sets
what moves it:

- **USB Gamepad 1** or **2**: the left stick or D-pad moves; A or B fires.
- **GPIO Joystick 1** or **2**: a joystick wired to the GPIO header (below).

The numeric keypad moves it too. A gamepad's other buttons are keys games
ask for:

| Gamepad button     | TRS-80                              |
|--------------------|-------------------------------------|
| A, B               | Fire                                |
| X                  | Space                               |
| Y, Start           | Enter                               |
| Home, Select+Start | BMTRS80's menu                      |

**Joysticks on the GPIO header**: set `gpio_joysticks=1` in `cmdline.txt`,
then reboot. The wiring is BMC64's "GPIO Config 1". The pins are active low
(each switch connects the pin to ground) and BMTRS80 turns on the Pi's
pull-ups:

| Signal | Joystick 1 (GPIO) | Joystick 2 (GPIO) |
|--------|-------------------|-------------------|
| Up     | 17                | 5                 |
| Down   | 18                | 6                 |
| Left   | 27                | 12                |
| Right  | 22                | 13                |
| Fire   | 23                | 19                |

In the menus either GPIO joystick moves the cursor and fire chooses, as a
gamepad's D-pad and A do. Ground is on pins 6, 9, 14, 20, 25, 30, 34 or 39
of the header. These are digital (switch) joysticks, like an Atari-style
stick.

## Mouse

A USB mouse is SDLTRS's emulated mouse, for programs that use it through
SDLTRS's mouse driver (`xtrsmous`).

## Display

SDLTRS draws the screen as the TRS-80 does: 64x16 characters on the Model
I and III, 80x24 on the Model 4, and its graphics. Its lines are shown
twice, filling a 4:3 screen as a TRS-80's monitor did. The display is set
to 720p at 60 Hz; on a Pi 4 or 5 BMTRS80 sets it to 60 Hz
itself (see [PI4.md](PI4.md)). SDLTRS keeps to the Pi's clock and the
picture is shown as soon as it is drawn.

*Video*, *Mode* changes the display's mode after a reboot: 720p or 1080p,
or composite video (below), and on the Pi 5 its resolution. It is kept in
`video.txt`. A `config.txt` from BMTRS80 0.1.0 sets the mode itself: the
menu offers to change it, and keeps the old one as `config.txt.bak`.

*Video*, *Monitor* shows the picture as SDLTRS draws it (white on black
unless its menu says otherwise), or as a green, amber or paper white
monitor. *Show Disk Lights* turns SDLTRS's disk drive lights at the bottom
of the screen on and off.

### Composite video

The Pi Zero, Zero 2 W, 2, 3 and the Pi 4 B can use a TV or monitor with a
composite (RCA) input instead of HDMI. This hasn't been tested with BMTRS80
yet. The Pi 5 needs HDMI.

1. With an HDMI display connected, choose *Video*, *Mode*, *Composite NTSC*
   or *Composite PAL*. Without one, change `sdtv_mode` in `video.txt` in a
   computer: `0` is NTSC (as the card comes), `2` is PAL; the Pi 4 B also
   needs the line `enable_tvout=1` there.
2. Switch off, and connect the video cable: to the Pi 2, 3 and 4's 3.5 mm
   jack (with a cable made for the Pi: others can have the wires in another
   order), the Pi Zero's two "TV" pads, or the Zero 2 W's test pads on its
   underside.
3. Unplug HDMI and switch on: the Pi uses composite when it finds no HDMI
   display.

If there is no picture, add `enable_tvout=1` to the end of `video.txt`. If
the edges are cut off, make *Video*, *Screen Size* smaller (90% usually
does). If the picture is too narrow on NTSC, add `aspect=1.125` to the line
in `cmdline.txt`; on PAL, `aspect=0.9375` makes it fill the screen's height.

On the Pi 2, 3 and 4 the sound comes from the same jack; if there is none, add
`audio_out=headphones` to `cmdline.txt`. The Pi Zero and Zero 2 W have no
headphone jack, so they have no sound with composite video.

## Networking and the web UI

BMTRS80 can join your network over Ethernet or Wi-Fi and serve a web page
for managing the SD card from any browser on the same network, so files can
be copied to and from the Pi without taking the card out. It is the web UI
from BMC64.

Turn it on in the menu's *Network*. For Ethernet, set *Network* to Ethernet
and reboot. For Wi-Fi, choose *Scan for Wi-Fi Networks*: the first time,
it offers to switch Wi-Fi on and reboot; after that it lists the networks
it can hear, strongest first. Pick yours: it fills in *Wi-Fi Network*, and
if the network needs a password, *Wi-Fi Password* is next. Then reboot.
Set *Wi-Fi Country* to your two letter country code too; it decides which
channels are allowed. A hidden network can be typed in under *Wi-Fi
Network* instead. Or, in `cmdline.txt` (on the same single line as the
other options):

- Ethernet: `network=ethernet`
- Wi-Fi: `network=wifi`, and copy `wpa_supplicant.conf.example` to
  `wpa_supplicant.conf` in the root of the card with your network's name,
  password and country.

Wi-Fi needs the files in the `firmware` folder, which `build_sdcard.sh` puts
there.

Once the Pi has an address, it is shown at the bottom of the screen for a
few seconds (`Web UI: http://192.168.1.50/`) and written to the log.
Open that address in a browser.

The web UI has:

- **Dashboard**: the Pi's model, address, uptime, temperature, power and
  throttling warnings and free space on the card. Buttons to **Restart**
  the TRS-80 (as switching it off and on), **Reboot** BMTRS80, **Shut
  Down** (the Pi halts; switch it off, then on again to restart; a Pi 400
  switches itself off, and its power key starts it again), and **Disable
  Web UI** until the next reboot.
  It also shows what is in the TRS-80's drives, with a button to **Eject**
  each, and **Take Screen Capture** saves the TRS-80's picture.
- **Files**: browse the SD card and USB sticks (a button for each drive
  while a stick is plugged in; reload the page after plugging one in);
  upload (or drag and drop) files into a folder, download, rename, delete,
  and create folders. Clicking a disk image **starts it**: it goes in drive
  :0 and the TRS-80 starts from it; a program (`.cmd`) is run, a cassette
  goes in the recorder and a saved state (`.t8s`) is loaded. An image's
  **Actions** also put it in a drive **while the TRS-80 runs**, for a game's
  second disk (the menu closes, if it is open).
  `cmdline.txt`, `config.txt`, `video.txt`, `bmtrs80.cfg`, `bmtrs80.t8c` and
  `wpa_supplicant.conf` can be **edited** in the browser; changes take
  effect after a reboot, and the previous version is kept as `.bak`.
- **Screen Captures**: see, download and delete them, or take one.
- **Profiles**: switch to one (the Pi reboots), make, rename and delete
  them, and edit their settings.
- **Update**: installs a BMTRS80 release zip that you downloaded (see
  [UPDATER.md](UPDATER.md)).

Uploads can't overwrite `cmdline.txt`, `config.txt`, `video.txt` or `wpa_supplicant.conf`
(edit them instead), or anything in `firmware`. Everything else, including
the kernels, can be replaced, so a new build of BMTRS80 can be uploaded and
started with **Reboot**. A mistake in `cmdline.txt` or `config.txt` can stop
the Pi starting, and then needs the card in a computer (the `.bak` copy
makes that easy).

The web UI is open to anyone on your network. To protect it with a PIN, set
`webui_pin=1234` in `cmdline.txt`; the browser then asks for a user name
(anything) and the PIN. To network without the web UI, set `webui=0`.

The network also sets the Pi's clock, so files saved on the card get the
right date and time. Set `timezone` to your offset from UTC in minutes, for
example `timezone=600` for UTC+10. *Network*, *Sync Time Now* shows when the
clock was last set, and sets it again.

## Options

`cmdline.txt` is a single line of `name=value` options separated by spaces.
BMTRS80's menu saves the options it changes to `bmtrs80.cfg`, one
`name=value` per line, and those win over `cmdline.txt`. Either file can be
edited from the web UI. SDLTRS's own options are in `bmtrs80.t8c` (see
SDLTRS's documentation for them).

| Option              | Values                       | Default  | What it does |
|---------------------|------------------------------|----------|--------------|
| `aspect`            | number                       | `1.0`    | Multiplies the width of the picture |
| `disk_activity`     | `0`, `1`                     | SDLTRS's | SDLTRS's disk drive lights (Video, Show Disk Lights) |
| `scale`             | 0.1 to 1.0                   | `1.0`    | Height of the picture as a fraction of the screen (Video, Screen Size; less for a TV that cuts off the edges) |
| `smooth`            | `0`, `1`                     | `0`      | Bilinear filtering instead of sharp pixels |
| `crt_shader`        | `0`, `1`                     | `0`      | CRT look (scanlines) from BMC64 |
| `crt_curvature`     | `0`, `1`                     | `0`      | With `crt_shader`, a curved screen |
| `crt_gpu`           | `0`, `1`                     | `1`      | Pi 4 and 5: the 3D GPU draws the smooth and CRT pictures; `0` has the ARM draw them (see [PI4.md](PI4.md)) |
| `resolution`        | `auto`, `1920x1080`, `1280x720` | `auto` | Pi 5 only (Video, Mode), with `video_driver=kms`: the display's resolution; `auto` keeps the one the firmware chose (the Pi 5's firmware ignores `hdmi_mode`) |
| `video_driver`      | `kms`, `hvs`, `firmware`     | `kms`    | Pi 4 and 5: `kms` runs the display at 60 Hz; `hvs` leaves the mode set in `video.txt`; `firmware` uses the firmware's framebuffer, if the others give trouble (see [PI4.md](PI4.md) and [PI5.md](PI5.md)) |
| `palette`           | `0` to `3`                   | `0`      | The monitor (Video, Monitor): as SDLTRS draws it, green, amber, paper white |
| `volume`            | 0 to 100                     | `100`    | Sound volume |
| `audio_out`         | `auto`, `hdmi`, `headphones` | `auto`   | Where the sound goes (`auto`: HDMI, or the headphone jack if the display takes no sound) |
| `audio_buffer_ms`   | 20 to 500                    | `60`     | Sound buffer; raise it if the sound breaks up (at least 40 on the Pi 5 and 32 on the Pi 4: a shorter one is raised to that, as their HDMI sound takes whole blocks) |
| `task_time_us`      | microseconds                 | `1000` (Pi 4 and 5), `0` (older) | The least time the network, Wi-Fi and the web UI get each frame; `0` is one turn a frame |
| `gpio_joysticks`    | `0`, `1`                     | `0`      | Joysticks on the GPIO header |
| `auto_dos`          | `0`, `1`                     | `1`      | The model's DOS goes in drive :0 when it is empty (Disks, Put the Model's DOS in Drive :0) |
| `joystick`          | `pad1`, `pad2`, `gpio1`, `gpio2`, `none` | `pad1` | What moves the TRS-80's joystick (Joystick) |
| `enable_logging`    | `off`, `uart`, `file`        | `off`    | Where the log goes (see Logging) |
| `network`           | `off`, `ethernet`, `wifi`    | `off`    | Networking (see Networking and the web UI) |
| `webui`             | `0`, `1`                     | `1`      | Web UI when networking is on |
| `webui_pin`         | digits                       | none     | PIN for the web UI |
| `timezone`          | minutes east of UTC          | `0`      | Time zone for the network clock |
| `usbpowerdelay`     | milliseconds                 | Circle's | Circle: wait for USB devices to power up (by default 300 ms, 510 ms behind a hub) |

## Logging

BMTRS80 logs what it is doing, which helps when something doesn't work:
the version, the display and sound set up, the ROMs found and the files
made from them, the model, devices coming and going, network status, and
SDLTRS's own messages. Choose where it goes with `enable_logging` in
`cmdline.txt`:

- **Off** (the default, also when `enable_logging` isn't set): no log.
- **UART**: the serial port, GPIO14 TX and GPIO15 RX at 115200 baud
  (all boards, the Pi 5 too). Needs a USB serial adapter.
- **File**: the serial port, and `bmtrs80.log` in the root of the SD
  card. The file starts with what was logged since boot, is written to the
  card every few seconds (and is complete after a crash, a hang or
  switching off), and starts again at boot once it is over 1 MB. Download
  it from the web UI's file manager to send with a bug report. Writing it
  costs a little time, so switch it off once you have what you need.

## Troubleshooting

**SDLTRS's stand-in ROM says the ROM is missing**: copy that model's ROM
to the `roms` folder (see [ROMS.txt](ROMS.txt)) and reboot. The log (see
Logging) says what BMTRS80 made from the chips there.

**A Model 4P says "Boot sector not found on disk"**: put LS-DOS (or
another Model 4 disk) in drive :0 and switch it off and on.

**LS-DOS asks for the date again and again**: LS-DOS 6.3.1's dates end in
2011. Type an earlier one.

**No picture**: uncomment `hdmi_safe=1` in `config.txt`. If that works, your
display doesn't accept 720p at 60 Hz; try another *Video*, *Mode*, or another
`hdmi_mode` in `video.txt`.

**No sound over HDMI**: try `hdmi_drive=2` in `config.txt`, or
`audio_out=hdmi` in `cmdline.txt`.

**Sound breaks up, or the menu's speed line is under 100%**: the Pi can't
keep up. Try a faster Pi, and for the sound alone, raise `audio_buffer_ms`
in `cmdline.txt`, e.g. to 100.

**The keys type the wrong characters**: the keyboard map is for a US
layout PC keyboard (see Keyboard).

**The TV cuts off the top and bottom of the picture or the menu**: many TVs
enlarge the picture and crop its edges (overscan). Make *Video*, *Screen
Size* smaller (90% usually does), or turn overscan off on the TV ("Just
Scan", "Screen Fit" or "1:1").

**Keyboard or gamepad not working**: unplug it and plug it in again;
devices can come and go while the emulator runs. Some keyboards need a
longer `usbpowerdelay` (add `usbpowerdelay=1000` to `cmdline.txt`).

**8BitDo M30 2.4G buttons are wrong**: its receiver can be left in Switch
mode, where it acts as a Switch Pro controller. With the pad connected,
hold Home (the heart) and D-pad Down for 5 seconds until the LEDs flash; it
goes back to its own mode and keeps it.
