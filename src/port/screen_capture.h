/*
 * screen_capture.h - PNG captures of the TRS-80's screen (screen_capture.c).
 *
 * The request functions for the web UI are from BMA800XL's
 * screen_capture_request.h, through BMNeXT and BMAmiga.
 *
 * This file is part of BMTRS80, a bare metal TRS-80 emulator for the
 * Raspberry Pi. See LICENSE for licensing details.
 */

#ifndef BMTRS80_SCREEN_CAPTURE_H_
#define BMTRS80_SCREEN_CAPTURE_H_

#include <stddef.h>

/* "000001-model4p.png", with the model's name. */
#define BMTRS80_CAPTURE_NUMBER_WIDTH 6
#define BMTRS80_CAPTURE_NUMBER_MAX 999999U
#define BMTRS80_CAPTURE_LABEL_MAX 40
#define BMTRS80_CAPTURE_FILENAME_MAX \
	(BMTRS80_CAPTURE_NUMBER_WIDTH + 1 + BMTRS80_CAPTURE_LABEL_MAX + 4)

#ifdef __cplusplus
extern "C" {
#endif

/* The key (Shift+F12): a capture of the next picture. */
void bmtrs80_capture_key(void);

/* Called while the TRS-80 runs (platform.c): saves its picture, if a capture
   was asked for (TRUE: it took a while). */
int bmtrs80_do_captures(void);
/* While a menu waits: the web UI is told that there is no picture. */
void bmtrs80_refuse_captures(void);

/* For the web UI. Only the caller whose request was accepted (not 0) may
   collect its result; with TIMEOUT it gives up. */
enum bmtrs80_capture_result {
	BMTRS80_CAPTURE_PENDING, BMTRS80_CAPTURE_SAVED,
	BMTRS80_CAPTURE_FAILED, BMTRS80_CAPTURE_TIMED_OUT
};
int bmtrs80_request_screen_capture(void);
enum bmtrs80_capture_result
bmtrs80_screen_capture_result(char name[BMTRS80_CAPTURE_FILENAME_MAX], int timeout);

#ifdef __cplusplus
}
#endif

#endif /* BMTRS80_SCREEN_CAPTURE_H_ */
