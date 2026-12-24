/*
 * videomode.h - the display's mode, in video.txt (videomode.c).
 *
 * This file is part of BMTRS80, a bare metal TRS-80 emulator for the
 * Raspberry Pi. See LICENSE for licensing details.
 */

#ifndef BMTRS80_VIDEOMODE_H_
#define BMTRS80_VIDEOMODE_H_

#include <stddef.h>

/* The modes, as names for a list (NULL at the end); NULL if this board's
   firmware doesn't take its mode from config.txt (the Pi 5). */
const char *const *bmtrs80_video_modes(void);
/* The one shown, or waiting for a reboot; -1 if it is none of them. */
int bmtrs80_video_mode(void);
/* A mode chosen that the display takes on at the next boot. */
int bmtrs80_video_mode_waits(void);
/* config.txt sets the mode itself, as on cards from before video.txt. */
int bmtrs80_video_mode_legacy(void);
/* Chooses a mode for the next boot. A legacy config.txt is changed to include
   video.txt, and kept as config.txt.bak. FALSE if it can't be, with the
   reason in WHY. */
int bmtrs80_set_video_mode(int mode, char *why, size_t size);

#endif /* BMTRS80_VIDEOMODE_H_ */
