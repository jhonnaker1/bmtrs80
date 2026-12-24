/*
 * BMA800XL - A bare metal Atari 800XL emulator for Raspberry Pi
 * Copyright (C) 2026 aminch <https://github.com/aminch>
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <https://www.gnu.org/licenses/>.
 *
 * Modified for BMTRS80 from BMA800XL's src/port/menu.c: its Video, Mode, for
 * a machine with one refresh rate.
 *
 * videomode.c - the display's mode, in video.txt.
 *
 * On the Pi Zero to 4 the firmware sets the display's mode as it boots, from
 * config.txt, which includes video.txt: a small file of its own, so that the
 * menu can write the mode without touching the rest of config.txt. One that
 * was edited by hand is replaced only when a mode is chosen in the menu. The
 * Pi 5's firmware ignores these settings (the "resolution" setting is its).
 */

#include <stdio.h>
#include <string.h>

#include "../host.h"
#include "bmtrs80.h"
#include "videomode.h"

#define VIDEO_CONFIG "video.txt"

enum { MODE_720P, MODE_1080P, MODE_NTSC, MODE_PAL };

static const char *const modes[] = {"720p 60Hz", "1080p 60Hz", NULL};
static const char *const modes_composite[] = {
	"720p 60Hz", "1080p 60Hz", "Composite NTSC 60Hz", "Composite PAL 50Hz", NULL
};

const char *const *bmtrs80_video_modes(void)
{
	int caps = host_display_caps();
	if (!(caps & HOST_DISPLAY_CONFIG))
		return NULL;
	return caps & HOST_DISPLAY_COMPOSITE ? modes_composite : modes;
}

/* The firmware's composite modes are 720x480 (NTSC) and 720x576 (PAL). */
static int mode_now(void)
{
	int w, h;
	host_display_size(&w, &h);
	if (w == 720 && (host_display_caps() & HOST_DISPLAY_COMPOSITE))
		return h == 480 ? MODE_NTSC : h == 576 ? MODE_PAL : -1;
	return h == 1080 ? MODE_1080P : h == 720 ? MODE_720P : -1;
}

static int pending = -1;

int bmtrs80_video_mode(void)
{
	return pending >= 0 ? pending : mode_now();
}

int bmtrs80_video_mode_waits(void)
{
	return pending >= 0;
}

/* video.txt for MODE. For 720p it is the same as the card's. The composite
   modes leave HDMI at 720p. */
static int write_video_config(int mode)
{
	int hdmi_mode = mode == MODE_1080P ? 16 : 4;
	char path[300];
	FILE *f;
	int ok;
	bmtrs80_card_path(path, sizeof path, "", VIDEO_CONFIG);
	f = fopen(path, "w");
	if (f == NULL)
		return FALSE;
	ok = fprintf(f,
	             "# The video mode, written by the BMTRS80 menu (Video, Mode) and\n"
	             "# included by config.txt. hdmi_mode: 4 is 720p 60 Hz, 16 is 1080p\n"
	             "# 60 Hz (the Pi 5 ignores it). sdtv_mode (composite): 0 is NTSC, 2 is\n"
	             "# PAL; the Pi 4 B also needs enable_tvout=1 for composite.\n"
	             "hdmi_group=1\n"
	             "hdmi_mode=%d\n"
	             "[pi4]\n"
	             "hdmi_group:1=1\n"
	             "hdmi_mode:1=%d\n"
	             "%s"
	             "[all]\n"
	             "sdtv_mode=%d\n",
	             hdmi_mode, hdmi_mode, mode >= MODE_NTSC ? "enable_tvout=1\n" : "",
	             mode == MODE_PAL ? 2 : 0) > 0;
	return fclose(f) == 0 && ok;
}

/* Does config.txt have "include video.txt"? */
static int config_includes_video(void)
{
	char path[300], line[160];
	FILE *f;
	int found = FALSE;
	bmtrs80_card_path(path, sizeof path, "", "config.txt");
	f = fopen(path, "r");
	if (f == NULL)
		return FALSE;
	while (!found && fgets(line, sizeof(line), f) != NULL) {
		char *p = line + strspn(line, " \t");
		if (strncmp(p, "include", 7) != 0 || (p[7] != ' ' && p[7] != '\t'))
			continue;
		p += 7 + strspn(p + 7, " \t");
		found = strncmp(p, VIDEO_CONFIG, strlen(VIDEO_CONFIG)) == 0
		     && strspn(p + strlen(VIDEO_CONFIG), " \t\r\n") == strlen(p + strlen(VIDEO_CONFIG));
	}
	fclose(f);
	return found;
}

/* A line of config.txt (after any spaces) that video.txt now sets:
   hdmi_group, hdmi_mode (also :1), sdtv_mode or enable_tvout. */
static int is_video_setting(const char *line)
{
	static const char *const keys[] = {"hdmi_group", "hdmi_mode", "sdtv_mode", "enable_tvout", NULL};
	size_t n = strcspn(line, ":= \t\r\n");
	int i;
	for (i = 0; keys[i] != NULL; i++)
		if (strlen(keys[i]) == n && strncmp(line, keys[i], n) == 0 && line[n] != '\0')
			return TRUE;
	return FALSE;
}

/* Moves the video mode out of a legacy config.txt: its video settings are
   commented out and "include video.txt" takes the first one's place, or
   goes at the end under [all] if that one is in a section such as [pi4].
   The old file is kept as config.txt.bak. */
static int move_video_config(void)
{
	enum { MAX = 16384 };
	static char old[MAX], out[2 * MAX + 256];
	static const char include[] = "include " VIDEO_CONFIG;
	char path[300], bak[300];
	const char *nl, *p;
	char *o = out;
	size_t n;
	int in_all = TRUE, inserted = FALSE, ok;
	FILE *f;

	bmtrs80_card_path(path, sizeof path, "", "config.txt");
	bmtrs80_card_path(bak, sizeof bak, "", "config.txt.bak");
	f = fopen(path, "rb");
	if (f == NULL)
		return FALSE;
	n = fread(old, 1, MAX, f);
	fclose(f);
	if (n == 0 || n >= MAX)
		return FALSE;
	old[n] = '\0';
	nl = strstr(old, "\r\n") != NULL ? "\r\n" : "\n";

	for (p = old; *p != '\0';) {
		const char *end = strchr(p, '\n');
		size_t len = end != NULL ? (size_t) (end - p) + 1 : strlen(p);
		const char *q = p + strspn(p, " \t");
		if (*q == '[')
			in_all = strncmp(q, "[all]", 5) == 0;
		if (is_video_setting(q)) {
			if (!inserted && in_all) {
				o += sprintf(o, "%s%s", include, nl);
				inserted = TRUE;
			}
			*o++ = '#';
		}
		memcpy(o, p, len);
		o += len;
		p += len;
	}
	if (!inserted) {
		if (o > out && o[-1] != '\n')
			o += sprintf(o, "%s", nl);
		o += sprintf(o, "%s[all]%s%s%s", nl, nl, include, nl);
	}

	f = fopen(bak, "wb");
	if (f == NULL)
		return FALSE;
	ok = fwrite(old, 1, n, f) == n;
	if (fclose(f) != 0 || !ok)
		return FALSE;
	f = fopen(path, "wb");
	if (f == NULL)
		return FALSE;
	ok = fwrite(out, 1, o - out, f) == (size_t) (o - out);
	return fclose(f) == 0 && ok;
}

int bmtrs80_video_mode_legacy(void)
{
	return bmtrs80_video_modes() != NULL && !config_includes_video();
}

int bmtrs80_set_video_mode(int mode, char *why, size_t size)
{
	int legacy = !config_includes_video();
	if (!write_video_config(mode)) {
		snprintf(why, size, "Cannot write " VIDEO_CONFIG);
		return FALSE;
	}
	if (legacy && !move_video_config()) {
		snprintf(why, size, "Cannot change config.txt");
		return FALSE;
	}
	printf("BMTRS80: video mode %s at the next boot\n", modes_composite[mode]);
	pending = mode == mode_now() ? -1 : mode;
	return TRUE;
}
