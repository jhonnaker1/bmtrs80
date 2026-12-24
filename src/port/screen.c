/*
 * screen.c - SDLTRS's screen on the display, for BMTRS80.
 *
 * SDLTRS draws the TRS-80's screen into an SDL surface (sdl_shim.c), at
 * its scale 1: 512x192 for the Model I and III's 64x16 characters, 640x240
 * for the Model 4's 80x24, with a border round it. A TRS-80's monitor
 * showed those lines tall, filling a 4:3 screen, so each is drawn twice
 * into the display's RGB565 frame buffer (where the menu's notifications
 * fit too), when SDLTRS has updated it.
 *
 * The colours: SDLTRS draws in its foreground and background colours
 * (white on black unless set otherwise in its menu, F7). The monitor
 * setting (palette=) shows them as they are, or as the green or amber of
 * a monitor's phosphor: the picture's brightness in that colour.
 *
 * This file is part of BMTRS80, a bare metal TRS-80 emulator for the
 * Raspberry Pi. See LICENSE for licensing details.
 */

#include <stdio.h>
#include <string.h>

#include "SDL.h"
#include "../host.h"
#include "bmtrs80.h"
#include "profiles.h"

static const char *const palette_names[BMTRS80_PALETTES] = {
	"As SDLTRS Draws It", "Green Screen", "Amber Screen", "Paper White"
};

/* The phosphors' colours at full brightness. */
static const uint8_t tints[BMTRS80_PALETTES][3] = {
	{255, 255, 255}, {51, 255, 102}, {255, 176, 0}, {240, 240, 228}
};

static uint16_t *fb;               /* the display's */
static int fb_pitch;
static int palette = -1;

static SDL_Surface *surface;       /* SDLTRS's screen */
static volatile int updated;
static int bottom_dirty;

int bmtrs80_palette(void)
{
	if (palette < 0) {
		palette = bmtrs80_option_int("palette", 0);
		if (palette < 0 || palette >= BMTRS80_PALETTES)
			palette = 0;
	}
	return palette;
}

void bmtrs80_set_palette(int p)
{
	char text[4];
	if (p < 0 || p >= BMTRS80_PALETTES)
		return;
	palette = p;
	snprintf(text, sizeof text, "%d", p);
	bmtrs80_save_setting("palette", text);
	updated = TRUE;
}

const char *bmtrs80_palette_name(int p)
{
	return p >= 0 && p < BMTRS80_PALETTES ? palette_names[p] : "";
}

void bmtrs80_screen_init(uint16_t *pixels, int pitch_px)
{
	fb = pixels;
	fb_pitch = pitch_px;
	bmtrs80_palette();
}

void bmtrs80_screen_resized(SDL_Surface *screen)
{
	surface = screen;
	updated = TRUE;
}

void bmtrs80_screen_touched(SDL_Surface *s)
{
	(void) s;
}

void bmtrs80_screen_updated(void)
{
	updated = TRUE;
}

static int scale_y(void)
{
	return surface != NULL && surface->h * 2 <= BMTRS80_FB_H ? 2 : 1;
}

/* An XRGB8888 pixel in RGB565, in the monitor's colour. */
static uint16_t to565(uint32_t p, int pal)
{
	unsigned r = (p >> 16) & 0xff, g = (p >> 8) & 0xff, b = p & 0xff;
	if (pal != 0) {
		unsigned y = (299 * r + 587 * g + 114 * b + 500) / 1000;
		r = tints[pal][0] * y / 255;
		g = tints[pal][1] * y / 255;
		b = tints[pal][2] * y / 255;
	}
	return (uint16_t) (((r & 0xf8) << 8) | ((g & 0xfc) << 3) | (b >> 3));
}

/* The surface's lines Y0 to Y1. */
static void copy_lines(int y0, int y1)
{
	int pal = bmtrs80_palette(), sy = scale_y(), x, y, w = surface->w;
	uint32_t last = 0;
	uint16_t last565 = to565(0, pal);
	if (w > BMTRS80_FB_W)
		w = BMTRS80_FB_W;
	for (y = y0; y < y1; y++) {
		const uint32_t *src = (const uint32_t *) ((const uint8_t *) surface->pixels
		                                          + (size_t) y * surface->pitch);
		uint16_t *dst = fb + (size_t) y * sy * fb_pitch;
		for (x = 0; x < w; x++) {
			uint32_t p = src[x] & 0xffffff;
			if (p != last) {
				last = p;
				last565 = to565(p, pal);
			}
			dst[x] = last565;
		}
		if (sy == 2)
			memcpy(dst + fb_pitch, dst, (size_t) w * sizeof *dst);
	}
}

/* How many of the picture's pixels at the bottom are drawn over (osd.c's
   notification). */
#define OVERLAY_PIXELS 48

void bmtrs80_screen_dirty_bottom(void)
{
	bottom_dirty = TRUE;
}

int bmtrs80_screen_copy(int force)
{
	if (fb == NULL || surface == NULL)
		return FALSE;
	if (force || updated) {
		updated = FALSE;
		copy_lines(0, surface->h);
		bottom_dirty = FALSE;
		return TRUE;
	}
	if (bottom_dirty) {
		int lines = OVERLAY_PIXELS / scale_y();
		copy_lines(surface->h > lines ? surface->h - lines : 0, surface->h);
		bottom_dirty = FALSE;
	}
	return FALSE;
}

void bmtrs80_screen_view(int *w, int *h, double *aspect)
{
	if (surface == NULL) {
		*w = 640;
		*h = 480;
	} else {
		*w = surface->w > BMTRS80_FB_W ? BMTRS80_FB_W : surface->w;
		*h = surface->h * scale_y();
		if (*h > BMTRS80_FB_H)
			*h = BMTRS80_FB_H;
	}
	*aspect = 4.0 / 3.0;
}
