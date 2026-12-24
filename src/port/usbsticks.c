/*
 * usbsticks.c - USB sticks for SDLTRS.
 *
 * The kernel mounts up to three FAT USB sticks as the FatFs volumes "USB:",
 * "USB2:" and "USB3:" (src/kernel.cpp, from BMA800XL). The menu's file
 * browser only knows the card's folders, so while a stick is in it shows
 * as a folder of that name in the card's top folder ("/USB:"), and a path
 * in it ("/USB:/games/x.dsk") stands for the stick's ("USB:/games/x.dsk").
 * On the Pi, fswrap.c puts the folders in the listing and the paths through
 * bmtrs80_usb_path() for every file call SDLTRS makes; SDLTRS is
 * unchanged.
 *
 * Pulling a stick out takes the disks loaded from it out of their drives
 * (once a second, from platform.c); bmtrs80.cfg keeps them, so they are
 * put in again at the next boot with the stick in. A program (.cmd) is
 * read into memory when it is run, so it stays there.
 *
 * From BMTI994A's usbsticks.c (after BMApple2's and BMA800XL's USB sticks).
 *
 * This file is part of BMTRS80, a bare metal TRS-80 emulator for the
 * Raspberry Pi. See LICENSE for licensing details.
 */

#include <stdio.h>
#include <string.h>
#include <strings.h>

#include "../host.h"
#include "bmtrs80.h"

/* The folder names the sticks have in the card's top folder. */
static const char *const kVolume[HOST_USB_STICKS] = {"USB:", "USB2:", "USB3:"};

/* PATH without the card's root folder ("/" on the Pi, the test's folder in
   the simulator) or the slashes at its start. */
static const char *after_root(const char *path)
{
	const char *root = bmtrs80_sd_root();
	size_t len = strlen(root);
	while (len > 0 && root[len - 1] == '/')
		len--;
	if (len > 0 && strncmp(path, root, len) == 0 && path[len] == '/')
		path += len;
	while (*path == '/')
		path++;
	return path;
}

int bmtrs80_usb_path(const char *path, char *out, size_t size)
{
	const char *p;
	int n;
	if (path == NULL)
		return -1;
	p = after_root(path);
	for (n = 0; n < HOST_USB_STICKS; n++) {
		size_t len = strlen(kVolume[n]);
		const char *root = host_usb_root(n);
		if (root == NULL || strncasecmp(p, kVolume[n], len) != 0 ||
		    (p[len] != '/' && p[len] != '\0'))
			continue;
		p += len;
		while (*p == '/')
			p++;
		if ((size_t)snprintf(out, size, "%s%s", root, p) >= size)
			return -1;
		return n;
	}
	return -1;
}

const char *bmtrs80_menu_path(const char *path, char *buf, size_t size)
{
	if (strncasecmp(path, "SD:/", 4) == 0)
		return path + 3;
	if (strncasecmp(path, "USB", 3) == 0 && strchr(path, ':') != NULL) {
		snprintf(buf, size, "/%s", path);
		return buf;
	}
	return path;
}

int bmtrs80_usb_stick_of(const char *path)
{
	char real[1024];
	int n = bmtrs80_usb_path(path, real, sizeof(real));
	if (n >= 0 || path == NULL)
		return n;
	/* A stick's own path ("USB:/x.dsk", or "usb/x.dsk" in the simulator) */
	while (path[0] == '.' && path[1] == '/')
		path += 2;
	for (n = 0; n < HOST_USB_STICKS; n++) {
		const char *root = host_usb_root(n);
		if (root != NULL && strncasecmp(path, root, strlen(root)) == 0)
			return n;
	}
	return -1;
}

int bmtrs80_usb_is_card_root(const char *path)
{
	const char *p;
	if (path == NULL)
		return 0;
	p = after_root(path);
	if (strncasecmp(p, "SD:", 3) == 0)
		p += 3;
	while (*p == '/')
		p++;
	return *p == '\0' || strcmp(p, ".") == 0 || strcmp(p, "./") == 0;
}

const char *bmtrs80_usb_folder(int i)
{
	int n;
	for (n = 0; n < HOST_USB_STICKS; n++) {
		if (host_usb_stick(n) != 0 && i-- == 0)
			return kVolume[n];
	}
	return NULL;
}

/* Takes the disks loaded from stick N out of their drives. SDLTRS writes
   to a disk image as the TRS-80 does; the stick is gone now, so what is
   left can't be. bmtrs80.t8c still names them if it was saved. */
static void eject_stick(int n)
{
	int ejected = 0;
	int drive;
	for (drive = 0; drive < BMTRS80_DRIVES; drive++) {
		const char *path = bmtrs80_disk(drive);
		if (path[0] == '\0' || bmtrs80_usb_stick_of(path) != n)
			continue;
		bmtrs80_set_disk(drive, NULL);
		ejected++;
	}
	printf("BMTRS80: USB stick %s removed: %d disk(s) taken out\n", kVolume[n], ejected);
}

void bmtrs80_check_usb_sticks(void)
{
	static unsigned last[HOST_USB_STICKS];
	int n;
	for (n = 0; n < HOST_USB_STICKS; n++) {
		unsigned now = host_usb_stick(n);
		if (last[n] != 0 && now != last[n])
			eject_stick(n);
		last[n] = now;
	}
}
