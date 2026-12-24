# Changelog

## 0.2.0 – 2026-12-24

Copy the card's new `config.txt` and `video.txt` along with the kernels.

- Screen captures: Shift+F12, or the web UI, saves the TRS-80's picture as a
  PNG file in the card's `screencaptures` folder
- Change disks from the web UI while the TRS-80 runs: put an image in any
  drive, or take one out, without starting it again
- Profiles: more than one TRS-80 on the card, each with its own model, disks
  and SDLTRS settings, from the menu or the web UI; New for Each Model makes
  one for every model at once, with empty drives, so each starts its own DOS
- An updater: BMTRS80 installs a release zip itself, from the web UI's
  Update page or copied to the card as `bmtrs80-update.zip`. It keeps the
  files you changed, backs up what it replaces and finishes after a power
  cut (docs/UPDATER.md)
- Video, Mode in the menu: 720p, 1080p or composite video, kept in the new
  `video.txt`
- Network, Sync Time Now: when the clock was last set, and setting it again
- USB sticks formatted as exFAT
- Save State and Load State show when each state was saved: on the Pi it was
  always 1970 (circle-newlib's own fix, from BMAtariST)
- Folders with many files open faster in the file browsers, BMTRS80's and
  SDLTRS's: what was read from the card is kept, up to 4 MB (from BMAmiga)
- DMK disks are read a whole track at a time, not 1 KB at a time with the
  TRS-80 waiting for each (from BMAmiga)
- The log has a `card:` line for every 10 seconds in which the card was
  used: the reads and writes, the time they took and the TRS-80's lowest
  speed (from BMAtariST)
- The Pi 4 uses the firmware's display driver for composite video by itself
- Building BMTRS80 no longer downloads anything from Codeberg: SDLTRS's
  source is kept in the repository, unmodified, instead of as a submodule

Fixes from BMAtariST, BMAmiga, BMMacintosh, BMDOS, BMA800XL and Circle:

- Changing a Wi-Fi setting in the menu no longer spoils a Wi-Fi key of 64
  hex digits (it lost its last one and was put in quotes) or a password
  with a quote in it
- The picture keeps its shape on displays narrower than 4:3, such as
  1280x1024 monitors: it was squashed to their width
- The CRT shader's scanlines no longer vanish where it can't draw as many
  lines as the display has, as curved and smooth at 1080 lines without the
  GPU
- Pi 4 and 5: three picture buffers instead of two, so a frame that is a
  little late no longer waits for the display, and the picture can't be
  changed while it is being shown
- Pi Zero, 2 and 3: 128 MB of GPU memory (`gpu_mem` in `config.txt`), which
  the CRT shader needs at 1080p
- Pi Zero, 2 and 3: USB no longer freezes with several keyboards, mice or
  gamepads on some hubs (Circle)
- USB devices BMTRS80 has no use for no longer get in the way of others
  plugged in after them, and unplugging one at the wrong moment no longer
  stops the Pi 4 and 5 (Circle)
- HDMI sound keeps its place when the Pi is busy (Circle)
- Two requests to the Pi's firmware at once, such as the Pi 5's fan reading
  the temperature, no longer get each other's answers; and Circle's timer
  can no longer stop for over an hour after losing a tick
- User Guide: PAL's shape with composite video
- Tested on a Pi 5 8GB, in two short runs of an earlier build of 0.2.0:
  games at 100% speed, a screen capture, New for Each Model and switching
  to one of its profiles, Wi-Fi and the clock. In the PC simulator: 155
  checks. The rest is not tested on a Pi yet, nor is the Pi 4 with this
  version

## 0.1.0 – 2026-11-28

The first BMTRS80: SDLTRS on the Pi, from BMTI994A 0.2.0.

- The TRS-80 Model I, III, 4 and 4P, and SDLTRS's clones, with SDLTRS
  (Codeberg, BSD 2-Clause) built unmodified against BMTRS80's own SDL 1.2
  layer
- The Model 4P on SDLTRS's free boot ROM, with no ROM file: it starts
  LS-DOS 6.3.1 from a disk the user puts on the card
- The Model I, III and 4 from the user's ROMs, as files or as MAME's chips,
  put together into SDLTRS's files when it starts
- Each model starts its own DOS by itself: LDOS 5.3.1 for the Model I,
  III and 4 (in its Model III mode, where most software runs; on the card:
  Roy Soltoff and William Schroeder let anyone redistribute it), LS-DOS
  6.3.1 for the 4P (the user's)
- Each model at its real speed, kept by the Z80's own cycles: a Model 4
  in its Model III mode ran twice as fast, from the start or after a
  reset (SDLTRS kept the 60 Hz timer's wait after switching to 30 Hz),
  and SDLTRS's whole millisecond timer ticks made the Model 4 4% fast
- Disks, Start in BASIC: drive :0 emptied and the TRS-80 started again in
  BASIC; Put the Model's DOS in Drive :0 (`auto_dos`) turns the DOS off
- A Model I, III or 4 with no DOS in drive :0 goes to BASIC (Break is
  held for it as it starts) instead of waiting for a disk: a blank screen
  on the Model I, "Diskette?" on the Model III and 4
- Floppy disks in drives :0 to :3, programs (.cmd), cassettes, ten saved
  states, all from the menu (F12) or the web UI; SDLTRS's own menu (F7)
  for the rest, its settings kept in bmtrs80.t8c
- The menu in the Model 4's characters, green on black; the monitor as it
  is drawn, or green, amber or white
- USB gamepads and GPIO joysticks as the TRS-80's joystick, USB mice as
  SDLTRS's mouse
- Tested in the PC simulator: the Model 4P's boot ROM; LS-DOS 6.3.1 started,
  listing and writing a disk; the Model I's and III's BASIC (with the
  user's MAME ROMs); the menu, settings, saved states, USB sticks and the
  web UI's requests. Run on a Pi 5 8GB and a Pi 4 Model B 4GB by the
  user: the Model I, III, 4 and 4P (LS-DOS on the free boot ROM), LDOS,
  games (Sea Dragon, Eliminator, Zaxxon), Start in BASIC, each at 100% of
  its speed, Wi-Fi and the web UI
