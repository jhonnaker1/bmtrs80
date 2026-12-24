# Testing and debugging BMTRS80 on a PC

BMTRS80 isn't tested in QEMU. On the Pi it runs bare metal, on the Circle
kernel with no Linux underneath, and QEMU's Raspberry Pi machines don't
emulate enough of the Pi (its VideoCore display, HDMI sound, USB and Wi-Fi
as BMTRS80 uses them) to run it. There would be nothing to strace either:
strace follows a Linux program's system calls, and BMTRS80 makes none.

What BMTRS80 has instead is a **PC simulator** (`tools/hostsim`, from
BMCoco): the same emulator code that runs on the Pi (SDLTRS and
BMTRS80's front end for it, `src/port/`, with its SDL layer), built as an ordinary program for
Linux or macOS, with a simulated display, sound, keyboard, joysticks and SD
card in place of the Pi's. Because it's an ordinary program, **gdb, lldb,
strace and the rest work on it** as on any other program.

## What it can and can't show

The simulator runs the TRS-80's emulation, its ROMs, the menu and
SDLTRS's, the ROM files made from MAME's chips, disks, saved states, and
BMTRS80's pacing and sound logic. A
problem in any of those usually shows up in it too.

It does **not** run the Pi side: the Circle kernel, the Pi's display and
sound drivers, USB, Wi-Fi and Circle's network stack, and the SD card
driver. And a PC is much faster than a Pi: the simulator says nothing about
whether a Pi keeps up (the menu's speed line, on the Pi, does).

So the simulator is the first place to look, and if a problem doesn't show
up there, the Pi's log (at the end of this page) is the next.

## Setting it up

You need a C compiler, `make`, `git`, `curl`, `unzip` and Python 3. No
Raspberry Pi toolchain is needed for the simulator.

**Linux** (Debian, Ubuntu, Raspberry Pi OS):

```
sudo apt install build-essential git curl unzip python3 gdb strace
```

**macOS**: install Xcode's command line tools (`xcode-select --install`),
which include `clang`, `make`, `git` and the `lldb` debugger.

Get the source, with zlib (a git submodule):

```
git clone https://github.com/jhonnaker1/bmtrs80
cd bmtrs80
git submodule update --init third_party/zlib
```

(`git clone --recursive` works too, but also fetches circle-stdlib, which
only the Pi build needs.)

Build and run the tests:

```
tools/hostsim/run_tests.sh
```

Tandy's ROMs can't be shipped, so most tests run the Model 4P on
SDLTRS's free boot ROM, with no disk. They check the first settings, the
screen, the sound output, the menu and SDLTRS's, settings, the joystick,
saved states, the web UI's requests, USB sticks and the power key. The
script's `text` command prints the TRS-80's screen as text (its video
memory), so the tests can read it.

They fetch LS-DOS 6.3.1 for the Model 4 (`ld4-631.zip`) from Tim Mann's
site into `~/.cache/bmtrs80` (checking its SHA-256) to start it on the
Model 4P, list its disk and write a file to it (`BMTRS80_LSDOS=none`
leaves this out). LS-DOS wants keys held longer than BASIC does:
`BMTRS80_SIM_TYPE_FRAMES=8` types slower.

With Tandy's ROMs, the Model I and III also start BASIC and run a program
typed in. Give them a folder with MAME's `trs80l2.zip` and `trs80m3.zip`
(or the files in them):

```
BMTRS80_ROMS=~/mame/roms tools/hostsim/run_tests.sh
```

Each test runs in its own folder under `tools/hostsim/out/`, which stands
in for the SD card, with its log (`log.txt`) and screenshots (`.ppm`).

## Using it live

```
tools/hostsim/live.sh
```

then open <http://127.0.0.1:8064/> in a browser. The TRS-80's screen,
sound, keyboard and gamepads are in the page, and F12 opens BMTRS80's menu
as on the Pi. The simulator's SD card is `tools/hostsim/out/live`, set up
as the Pi's. Give it a folder with your ROMs (MAME's `trs80l2.zip` and
`trs80m3.zip` are unzipped into `roms`); without one it is a Model 4P, and
LS-DOS from `~/.cache/bmtrs80` goes in its `disks` folder if the tests
fetched it:

```
tools/hostsim/live.sh /path/to/your/mame/roms
```

Options from `cmdline.txt` go in `BMTRS80_CMDLINE`:

```
BMTRS80_CMDLINE="volume=50" tools/hostsim/live.sh
```

Its messages (the same as the Pi's log, SDLTRS's included) go to the
terminal. Ctrl+C stops it.

## Debugging it

### Where is it stuck? (gdb or lldb)

Start it live as above, get it into the state where it's stuck, and attach
a debugger to it from another terminal.

Linux:

```
sudo gdb -p $(pgrep -f build/bmtrs80_sim)
(gdb) thread apply all bt
```

macOS:

```
lldb -p $(pgrep -f build/bmtrs80_sim)
(lldb) thread backtrace all
```

The backtrace shows where each thread is, in BMTRS80's and SDLTRS's
source (the simulator is built with debugging information). When the
emulation is running normally, the main thread is somewhere under
`z80_run()` (SDLTRS's Z80), often in `bmtrs80_delay()` (keeping to real
time) or `bmtrs80_poll()`. Type `continue` to let it go on, or `detach` and `quit` to leave it
running.

To run it under the debugger from the start instead, run it from its SD
card folder:

```
cd tools/hostsim/out/live
BMTRS80_LIVE=8064 BMTRS80_CMDLINE="root=." gdb ../../build/bmtrs80_sim
(gdb) run < /dev/null
```

and press Ctrl+C in gdb when it's stuck.

### Scripts

The simulator can also run a script of key presses, typing and
screenshots on its standard input, with time measured in frames, so that a
problem can be repeated exactly. For example:

```
cd tools/hostsim/out/live
printf '300 shot screen.ppm\n310 key 0x45 1\n312 key 0x45 0\n340 shot menu.ppm\n341 quit\n' |
    BMTRS80_CMDLINE="root=." ../../build/bmtrs80_sim
```

saves the screen at frame 300, presses F12 (USB HID usage 0x45) and
saves the menu at frame 340. The commands are listed at the top of
`tools/hostsim/host_sim.c`, and `tools/hostsim/run_tests.sh` has many
examples.

Useful settings, as environment variables:

| Variable                        | Does                                                       |
|---------------------------------|------------------------------------------------------------|
| `BMTRS80_CMDLINE`             | Options as in `cmdline.txt` (`root=.` is the SD card)      |
| `BMTRS80_REFRESH`             | The display's refresh rate (default 60)                    |
| `BMTRS80_SIM_RATE`            | The sound output's rate (48000 for a Pi 4 or 5's HDMI)     |
| `BMTRS80_IP`                  | Pretend the network is up with this address (from frame 100) |
| `BMTRS80_WIFI`                | Pretend Wi-Fi is running, with a few networks to choose from |
| `BMTRS80_REFRESH_LATER`       | Change the display's refresh rate to this at frame 30      |
| `BMTRS80_USB`                 | USB sticks plugged in from the start (1 to 3): the folders `usb/`, `usb2/` and `usb3/`; the script's `usb` command plugs one in or pulls it out |
| `BMTRS80_SOUND_MIN_MS`         | The board's shortest sound buffer, as the Pi 4 (32) and 5 (40) have |
| `BMTRS80_DEBUG_PC`            | Print the Z80's PC, the speed (as the menu shows it) and the model each second |
| `BMTRS80_SIM_TYPE_FRAMES`     | Frames each typed key is held (and then let go), 3 by default |

## On the Pi itself

On the Pi there is no debugger or strace, but there is a log. Add
`enable_logging=file` to the line in `cmdline.txt`, and BMTRS80 writes
`bmtrs80.log` in the root of the SD card (and to the serial port: GPIO14
TX and GPIO15 RX at 115200 baud, for a USB serial adapter, which keeps
working even when the SD card doesn't).

What the log shows:

- The Pi, the display and sound, the ROMs made from MAME's chips, the
  model.
- SDLTRS's own messages (a ROM or disk it can't open).
- If the emulation stops moving for 3 seconds, `Emulator has not moved for
  3 s; last seen:` and what it was doing. That line is the most useful one
  for a hang.

When something goes wrong, the most helpful report has:

1. What you did, step by step, and what happened.
2. The BMTRS80 version and which Pi.
3. `bmtrs80.log` from the card, with `enable_logging=file` (taking the
   card out right after the problem; the log is written as it goes).
4. Your `cmdline.txt`, `bmtrs80.cfg` and `bmtrs80.t8c`, and the list of
   files in `roms`.
5. If it involves a disk or program, which one, or the file if
   it's free to share.
