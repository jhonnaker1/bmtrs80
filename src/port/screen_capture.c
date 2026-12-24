/*
 * screen_capture.c - PNG captures of the TRS-80's screen.
 *
 * Shift+F12 (input.c) or the web UI's button saves the picture SDLTRS drew,
 * in the monitor colour chosen, before the display's scaling, filters and
 * messages, as the next number in the card's screencaptures folder. Files
 * there are never overwritten.
 *
 * The files' names and the web UI's requests are BMA800XL's (through
 * BMAtariST, BMMacintosh, BMNeXT and BMAmiga). The PNGs are written here,
 * with zlib: a picture of up to 256 colours has a palette, any other is RGB.
 *
 * Circle's heap doesn't take back blocks over 512 KB, so the picture has one
 * buffer, for the largest there is, made at the first capture and kept; the
 * PNG is compressed a piece at a time.
 *
 * This file is part of BMTRS80, a bare metal TRS-80 emulator for the
 * Raspberry Pi. See LICENSE for licensing details.
 */

#include <dirent.h>
#include <errno.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>
#include <zlib.h>

#include "bmtrs80.h"
#include "osd.h"
#include "screen_capture.h"

#define CAPTURE_FOLDER "screencaptures"

/* Little is gained by more on pictures like these, and the TRS-80 waits. */
#define COMPRESSION 3

/* The largest picture (the frame buffer, screen.c), each line after its PNG
   filter byte. */
#define MAX_W BMTRS80_FB_W
#define MAX_H BMTRS80_FB_H
static uint8_t *raw;
static int raw_w, raw_h;

/* ---- PNG ---------------------------------------------------------------------- */

static void put32(uint8_t *p, uint32_t v)
{
	p[0] = v >> 24;
	p[1] = v >> 16;
	p[2] = v >> 8;
	p[3] = v;
}

static int write_chunk(FILE *f, const char *type, const uint8_t *data, uint32_t size)
{
	uint8_t head[8], tail[4];
	uLong crc;
	put32(head, size);
	memcpy(head + 4, type, 4);
	crc = crc32(0, head + 4, 4);
	if (size > 0)
		crc = crc32(crc, data, size);
	put32(tail, crc);
	return fwrite(head, 1, 8, f) == 8
	       && (size == 0 || fwrite(data, 1, size, f) == size)
	       && fwrite(tail, 1, 4, f) == 4;
}

/* The picture's colours, up to 256, by a small hash table. */
enum { SLOTS = 1024 };
static uint32_t slot_colour[SLOTS];
static int16_t slot_number[SLOTS];

static unsigned find_slot(uint32_t c)
{
	unsigned slot = (c * 0x9e3779b1u) >> 22;
	while (slot_number[slot] >= 0 && slot_colour[slot] != c)
		slot = (slot + 1) % SLOTS;
	return slot;
}

/* Makes the picture one of palette indices, in place (they take less room
   than the colours). Returns the number of colours, or 0, the picture as it
   was, if there are more than 256. */
static int index_picture(uint8_t palette[256 * 3])
{
	const size_t rgb_line = (size_t) raw_w * 3 + 1;
	uint32_t last = 0xffffffff;
	uint8_t last_index = 0, *out = raw;
	int colours = 0, x, y;

	memset(slot_number, 0xff, sizeof slot_number);
	for (y = 0; y < raw_h; y++) {
		const uint8_t *in = raw + y * rgb_line + 1;
		for (x = 0; x < raw_w; x++, in += 3) {
			uint32_t c = (uint32_t) in[0] << 16 | (uint32_t) in[1] << 8 | in[2];
			unsigned slot;
			if (c == last)
				continue;
			last = c;
			slot = find_slot(c);
			if (slot_number[slot] >= 0)
				continue;
			if (colours == 256)
				return 0;
			slot_colour[slot] = c;
			slot_number[slot] = (int16_t) colours;
			memcpy(palette + colours * 3, in, 3);
			colours++;
		}
	}
	last = 0xffffffff;
	for (y = 0; y < raw_h; y++) {
		const uint8_t *in = raw + y * rgb_line + 1;
		*out++ = 0;
		for (x = 0; x < raw_w; x++, in += 3) {
			uint32_t c = (uint32_t) in[0] << 16 | (uint32_t) in[1] << 8 | in[2];
			if (c != last) {
				last = c;
				last_index = (uint8_t) slot_number[find_slot(c)];
			}
			*out++ = last_index;
		}
	}
	return colours;
}

/* The picture's SIZE bytes, compressed, as IDAT chunks. */
static int write_data(FILE *f, size_t size)
{
	static uint8_t piece[32 * 1024];
	z_stream z;
	int r, ok = TRUE;
	memset(&z, 0, sizeof z);
	if (deflateInit(&z, COMPRESSION) != Z_OK)
		return FALSE;
	z.next_in = raw;
	z.avail_in = (uInt) size;
	do {
		z.next_out = piece;
		z.avail_out = sizeof piece;
		r = deflate(&z, Z_FINISH);
		if (r != Z_OK && r != Z_STREAM_END && r != Z_BUF_ERROR)
			ok = FALSE;
		if (ok && z.avail_out < sizeof piece)
			ok = write_chunk(f, "IDAT", piece, (uint32_t) (sizeof piece - z.avail_out));
	} while (ok && r != Z_STREAM_END);
	deflateEnd(&z);
	return ok;
}

static int write_png(FILE *f)
{
	static const uint8_t signature[8] = {0x89, 'P', 'N', 'G', '\r', '\n', 0x1a, '\n'};
	uint8_t header[13], palette[256 * 3];
	int colours = index_picture(palette);

	put32(header, raw_w);
	put32(header + 4, raw_h);
	header[8] = 8;                      /* bits */
	header[9] = colours > 0 ? 3 : 2;    /* palette or RGB */
	header[10] = header[11] = header[12] = 0;
	return fwrite(signature, 1, 8, f) == 8
	       && write_chunk(f, "IHDR", header, sizeof header)
	       && (colours == 0 || write_chunk(f, "PLTE", palette, colours * 3))
	       && write_data(f, ((size_t) raw_w * (colours > 0 ? 1 : 3) + 1) * raw_h)
	       && write_chunk(f, "IEND", NULL, 0);
}

/* ---- File names ------------------------------------------------------------- */

/* The number NAME starts with, or 0 if it isn't a capture's. */
static unsigned capture_number(const char *name)
{
	unsigned n = 0;
	int i;
	for (i = 0; i < BMTRS80_CAPTURE_NUMBER_WIDTH; i++) {
		if (name[i] < '0' || name[i] > '9')
			return 0;
		n = n * 10 + (name[i] - '0');
	}
	return name[i] == '-' ? n : 0;
}

/* One more than the highest number in the folder, or 0 if it can't be read. */
static unsigned next_number(const char *folder)
{
	unsigned highest = 0;
	struct dirent *e;
	DIR *dir = opendir(folder);
	if (dir == NULL) {
		printf("Screen capture: cannot open %s: %s\n", folder, strerror(errno));
		return 0;
	}
	while ((e = readdir(dir)) != NULL) {
		unsigned n = capture_number(e->d_name);
		if (n > highest)
			highest = n;
	}
	closedir(dir);
	return highest + 1;
}

/* "model4p", from "TRS-80 Model 4P". */
static void machine_label(char label[BMTRS80_CAPTURE_LABEL_MAX])
{
	const char *p = bmtrs80_machine_text();
	int n = 0;
	if (strncmp(p, "TRS-80 ", 7) == 0)
		p += 7;
	for (; *p != '\0' && n < BMTRS80_CAPTURE_LABEL_MAX - 1; p++) {
		if (*p >= 'A' && *p <= 'Z')
			label[n++] = *p - 'A' + 'a';
		else if ((*p >= 'a' && *p <= 'z') || (*p >= '0' && *p <= '9'))
			label[n++] = *p;
	}
	label[n] = '\0';
}

/* ---- Captures ----------------------------------------------------------------- */

/* Saves the picture taken; NAME is the file's. */
static int save_capture(char name[BMTRS80_CAPTURE_FILENAME_MAX])
{
	char folder[256], path[256 + 1 + BMTRS80_CAPTURE_FILENAME_MAX];
	char label[BMTRS80_CAPTURE_LABEL_MAX];
	unsigned number;
	int written, closed;
	FILE *f;

	bmtrs80_card_path(folder, sizeof folder, "", CAPTURE_FOLDER);
	if (mkdir(folder, 0777) != 0 && errno != EEXIST) {
		printf("Screen capture: cannot create %s: %s\n", folder, strerror(errno));
		return FALSE;
	}
	/* The folder is read each time: the web UI can change it. */
	number = next_number(folder);
	if (number == 0)
		return FALSE;
	if (number > BMTRS80_CAPTURE_NUMBER_MAX) {
		printf("Screen capture: no numbers left in %s\n", folder);
		return FALSE;
	}
	machine_label(label);
	snprintf(name, BMTRS80_CAPTURE_FILENAME_MAX, "%0*u-%s.png",
	         BMTRS80_CAPTURE_NUMBER_WIDTH, number, label);
	snprintf(path, sizeof path, "%s/%s", folder, name);
	f = fopen(path, "wb");
	if (f == NULL) {
		printf("Screen capture: cannot create %s: %s\n", path, strerror(errno));
		return FALSE;
	}
	written = write_png(f);
	closed = fclose(f) == 0;
	if (!written || !closed) {
		printf("Screen capture: cannot write %s\n", path);
		unlink(path);
		return FALSE;
	}
	printf("Screen capture saved: %s (%dx%d)\n", path, raw_w, raw_h);
	return TRUE;
}

static int key_pending;

void bmtrs80_capture_key(void)
{
	key_pending = TRUE;
}

/* The web UI's request, from BMA800XL. */
enum {
	STATE_IDLE, STATE_QUEUED, STATE_SAVING, STATE_SAVED, STATE_FAILED, STATE_ABANDONED
};
static int web_state;
static char web_name[BMTRS80_CAPTURE_FILENAME_MAX];

static int change_state(int from, int to)
{
	return __atomic_compare_exchange_n(&web_state, &from, to, 0,
	                                   __ATOMIC_ACQ_REL, __ATOMIC_ACQUIRE);
}

int bmtrs80_request_screen_capture(void)
{
	return change_state(STATE_IDLE, STATE_QUEUED);
}

enum bmtrs80_capture_result
bmtrs80_screen_capture_result(char name[BMTRS80_CAPTURE_FILENAME_MAX], int timeout)
{
	for (;;) {
		int state = __atomic_load_n(&web_state, __ATOMIC_ACQUIRE);
		if (state == STATE_SAVED || state == STATE_FAILED) {
			if (state == STATE_SAVED)
				strcpy(name, web_name);
			__atomic_store_n(&web_state, STATE_IDLE, __ATOMIC_RELEASE);
			return state == STATE_SAVED ? BMTRS80_CAPTURE_SAVED
			                            : BMTRS80_CAPTURE_FAILED;
		}
		if (!timeout)
			return BMTRS80_CAPTURE_PENDING;
		if (state == STATE_IDLE || state == STATE_ABANDONED
		    || (state == STATE_QUEUED && change_state(state, STATE_IDLE))
		    || (state == STATE_SAVING && change_state(state, STATE_ABANDONED)))
			return BMTRS80_CAPTURE_TIMED_OUT;
	}
}

static int web_waiting(void)
{
	return __atomic_load_n(&web_state, __ATOMIC_ACQUIRE) == STATE_QUEUED;
}

/* The TRS-80's picture into raw, as red, green and blue. */
static int take_picture(void)
{
	const uint16_t *fb;
	double aspect;
	int pitch, x, y;
	if (raw == NULL)
		raw = malloc(((size_t) MAX_W * 3 + 1) * MAX_H);
	fb = bmtrs80_framebuffer(&pitch);
	if (raw == NULL || fb == NULL)
		return FALSE;
	/* Drawn again: a message or the disk line may be on it. */
	bmtrs80_screen_copy(TRUE);
	bmtrs80_screen_view(&raw_w, &raw_h, &aspect);
	for (y = 0; y < raw_h; y++) {
		const uint16_t *in = fb + (size_t) y * pitch;
		uint8_t *out = raw + ((size_t) raw_w * 3 + 1) * y;
		*out++ = 0;                 /* the PNG filter: none */
		for (x = 0; x < raw_w; x++) {
			unsigned p = in[x], r = p >> 11, g = (p >> 5) & 63, b = p & 31;
			*out++ = (uint8_t) (r << 3 | r >> 2);
			*out++ = (uint8_t) (g << 2 | g >> 4);
			*out++ = (uint8_t) (b << 3 | b >> 2);
		}
	}
	return TRUE;
}

/* Tells whoever asked. */
static void finish(int web, int saved, const char *name)
{
	char text[BMTRS80_CAPTURE_FILENAME_MAX + 8];
	key_pending = FALSE;
	if (saved)
		snprintf(text, sizeof text, "Saved: %s", name);
	osd_notify(saved ? text : "Screen capture failed");
	if (web) {
		if (saved)
			strcpy(web_name, name);
		/* Given up on meanwhile: nobody collects it. */
		if (!change_state(STATE_SAVING, saved ? STATE_SAVED : STATE_FAILED))
			__atomic_store_n(&web_state, STATE_IDLE, __ATOMIC_RELEASE);
	}
}

int bmtrs80_do_captures(void)
{
	char name[BMTRS80_CAPTURE_FILENAME_MAX] = "";
	int web;
	if (!key_pending && !web_waiting())
		return FALSE;
	web = change_state(STATE_QUEUED, STATE_SAVING);
	finish(web, take_picture() && save_capture(name), name);
	return TRUE;
}

void bmtrs80_refuse_captures(void)
{
	if (!change_state(STATE_QUEUED, STATE_SAVING))
		return;
	printf("Screen capture: a menu is open\n");
	if (!change_state(STATE_SAVING, STATE_FAILED))
		__atomic_store_n(&web_state, STATE_IDLE, __ATOMIC_RELEASE);
}
