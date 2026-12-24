BMTRS80 - bare metal TRS-80 emulator for the Raspberry Pi
===========================================================

Copy everything here to the root of a FAT32 SD card and boot a Raspberry
Pi from it (Pi 5, 500, 4, 400, 3, Zero 2 W, 2, Zero), with a USB keyboard
(and a gamepad if you like) connected.

The ROMs: the Model I, III and 4 start from Tandy's ROMs, which are
copyrighted, so they are not included. Copy yours into the roms folder
(see roms/README.txt): level2.rom and model3.rom, or MAME's trs80l2 and
trs80m3 sets, unzipped. The Model 4P needs none.

Each model starts its DOS by itself: LDOS 5.3.1 for the Model I, III and
4 (on the card, in disks: see licenses/ldos.txt), and LS-DOS 6.3.1 for the
4P: get it from Tim Mann's site (https://tim-mann.org/misosys.html,
the Model 4 disk image, ld4-631.zip) and put ld4-631.dsk in the disks
folder. Their dates end in 2011. For BASIC instead: F12, Disks, Start in
BASIC (or turn off Put the Model's DOS in Drive :0 there).

The first time, it is a Model I starting LDOS if level2.rom is there, and
otherwise a Model 4P starting LS-DOS. F12, Machine, changes the model, and
its DOS goes in drive :0.

Disks: F12, Disks, a drive, Insert a Disk, and choose an image (JV1, JV3
or DMK: .dsk, .dmk). Programs (.cmd) and cassettes (.cas, .cpt, .wav):
F12, Programs and Cassettes.

USB sticks (FAT32 or exFAT, up to three): while one is in, it is the folder USB: in
the card's top folder in the menu's file browser.

  F12        BMTRS80's menu        F7           SDLTRS's menu
  Esc        Break                 Home         Clear
  F10        the reset button      Shift+F10    off and on
  Shift+F12  save a screen capture (in the screencaptures folder)

Gamepads are the joystick: stick or D-pad to move, A or B to fire, X
Space, Y Enter, Home (or Select+Start) for the menu.

Saved states: F12, Save State and Load State (in the states folder).
SDLTRS's settings (the model, the disks and the rest) are in bmtrs80.t8c;
F12, Machine, Keep These Settings saves them.

Profiles: F12, Profiles, keeps more than one TRS-80, each with its own
model, disks and settings.

Networking: choose Ethernet or Wi-Fi under Network in the menu (or add
network=ethernet or network=wifi to cmdline.txt), then open the address
shown on screen in a browser to manage the files on this card and start
disks and programs.

To update BMTRS80, copy a new release's zip here as bmtrs80-update.zip and
start BMTRS80, or use the web UI's Update page.

No need to shut down: just switch it off.

Licences: BMTRS80 is under the GPL version 3 (LICENSE.txt); the licenses
folder has the notices for other projects' code it includes (SDLTRS and
the rest), and the firmware folder the Raspberry Pi and Wi-Fi firmware's
licences.

Options are in cmdline.txt; see docs/USER_GUIDE.md in BMTRS80's source
for all of them: https://github.com/jhonnaker1/bmtrs80
