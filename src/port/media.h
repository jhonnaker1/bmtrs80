/*
 * media.h - the TRS-80's drives and what is in them (media.c).
 *
 * This file is part of BMTRS80, a bare metal TRS-80 emulator for the
 * Raspberry Pi. See LICENSE for licensing details.
 */

#ifndef BMTRS80_MEDIA_H_
#define BMTRS80_MEDIA_H_

#include <stddef.h>

#include "bmtrs80.h"

/* The drives, by number: the floppy drives :0 to :3 and the cassette
   recorder. */
enum {
	MEDIA_CASSETTE = BMTRS80_DRIVES,
	MEDIA_DRIVES
};

/* The image types each takes (lower case, NULL at the end). */
extern const char *const bmtrs80_floppy_exts[];
extern const char *const bmtrs80_cassette_exts[];

struct bmtrs80_drive {
	char id[8];          /* "d0", "cas" */
	char name[16];       /* "Drive :0", "Cassette" */
	const char *kind;    /* "floppy" or "cas" */
	const char *image;   /* the path, or NULL */
};

void bmtrs80_media_get(int drive, struct bmtrs80_drive *d);

/* Puts the image PATH in DRIVE, in place of the one there, or takes that out,
   as the TRS-80 runs. FALSE if it can't be done, with the reason in WHY. */
int bmtrs80_media_insert(int drive, const char *path, char *why, size_t size);
int bmtrs80_media_eject(int drive, char *why, size_t size);

#endif /* BMTRS80_MEDIA_H_ */
