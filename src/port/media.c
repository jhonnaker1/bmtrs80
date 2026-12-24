/*
 * media.c - putting disks in the TRS-80's drives and taking them out, for the
 * web UI (webjob.c).
 *
 * The drives themselves are platform.c's: a disk or a cassette changes as the
 * TRS-80 runs. What the menu leaves to whoever is choosing is checked here:
 * that the file is one for that drive, and that it isn't in another already
 * (two drives writing to one image ruin it). Hard disks are left to SDLTRS's
 * menu (F7): one can't be changed under the running TRS-80.
 *
 * The idea and the web UI's side are BMNeXT's, through BMAmiga.
 *
 * This file is part of BMTRS80, a bare metal TRS-80 emulator for the
 * Raspberry Pi. See LICENSE for licensing details.
 */

#include <stdio.h>
#include <string.h>
#include <strings.h>
#include <sys/stat.h>

#include "media.h"

const char *const bmtrs80_floppy_exts[] = {"dsk", "dmk", "jv1", "jv3", NULL};
const char *const bmtrs80_cassette_exts[] = {"cas", "cpt", "wav", NULL};

void bmtrs80_media_get(int drive, struct bmtrs80_drive *d)
{
	const char *image;
	memset(d, 0, sizeof *d);
	if (drive < MEDIA_CASSETTE) {
		snprintf(d->id, sizeof d->id, "d%d", drive & 3);
		snprintf(d->name, sizeof d->name, "Drive :%d", drive & 3);
		d->kind = "floppy";
		image = bmtrs80_disk(drive);
	} else {
		snprintf(d->id, sizeof d->id, "cas");
		snprintf(d->name, sizeof d->name, "Cassette");
		d->kind = "cas";
		image = bmtrs80_cassette();
	}
	d->image = image[0] != '\0' ? image : NULL;
}

static int has_ext(const char *path, const char *const exts[])
{
	const char *slash = strrchr(path, '/');
	const char *dot = strrchr(slash != NULL ? slash : path, '.');
	int i;
	for (i = 0; dot != NULL && exts[i] != NULL; i++)
		if (strcasecmp(dot + 1, exts[i]) == 0)
			return TRUE;
	return FALSE;
}

/* Whether A and B are the same file: FAT's names don't differ in case, and
   SDLTRS's menu can leave a "./" or a "//" in a path. */
static int same_file(const char *a, const char *b)
{
	for (;;) {
		while (a[0] == '/' && (a[1] == '/' || (a[1] == '.' && a[2] == '/')))
			a += a[1] == '/' ? 1 : 2;
		while (b[0] == '/' && (b[1] == '/' || (b[1] == '.' && b[2] == '/')))
			b += b[1] == '/' ? 1 : 2;
		if (strncasecmp(a, b, 1) != 0)
			return FALSE;
		if (*a == '\0')
			return TRUE;
		a++;
		b++;
	}
}

/* Whether PATH can go in DRIVE; if not, WHY says so. */
static int usable(int drive, const char *path, char *why, size_t size)
{
	struct stat st;
	int other;
	if (stat(path, &st) != 0 || S_ISDIR(st.st_mode)) {
		snprintf(why, size, "The file can't be read.");
		return FALSE;
	}
	if (!has_ext(path, drive < MEDIA_CASSETTE ? bmtrs80_floppy_exts : bmtrs80_cassette_exts)) {
		snprintf(why, size, "Not an image for that drive.");
		return FALSE;
	}
	if (st.st_size == 0) {
		snprintf(why, size, "The file is empty.");
		return FALSE;
	}
	for (other = 0; other < MEDIA_DRIVES; other++) {
		struct bmtrs80_drive d;
		bmtrs80_media_get(other, &d);
		if (other != drive && d.image != NULL && same_file(d.image, path)) {
			snprintf(why, size, "It is already in %s.", d.name);
			return FALSE;
		}
	}
	return TRUE;
}

int bmtrs80_media_insert(int drive, const char *path, char *why, size_t size)
{
	char buf[640];
	int r;
	if (drive < 0 || drive >= MEDIA_DRIVES) {
		snprintf(why, size, "There is no such drive.");
		return FALSE;
	}
	path = bmtrs80_menu_path(path, buf, sizeof buf);
	if (!usable(drive, path, why, size))
		return FALSE;
	r = drive < MEDIA_CASSETTE ? bmtrs80_set_disk(drive, path) : bmtrs80_set_cassette(path);
	if (r != 0) {
		snprintf(why, size, "The image can't be used.");
		return FALSE;
	}
	return TRUE;
}

int bmtrs80_media_eject(int drive, char *why, size_t size)
{
	struct bmtrs80_drive d;
	if (drive < 0 || drive >= MEDIA_DRIVES) {
		snprintf(why, size, "There is no such drive.");
		return FALSE;
	}
	bmtrs80_media_get(drive, &d);
	if (d.image == NULL) {
		snprintf(why, size, "There is nothing in it.");
		return FALSE;
	}
	if (drive < MEDIA_CASSETTE)
		bmtrs80_set_disk(drive, NULL);
	else
		bmtrs80_set_cassette(NULL);
	return TRUE;
}
