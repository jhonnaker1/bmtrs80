/*
 * platform.c - SDLTRS's platform layer for BMTRS80.
 *
 * Does what SDLTRS's main.c does, on top of the Circle kernel services in
 * src/host.h: reads SDLTRS's settings (bmtrs80.t8c on the card, made with
 * the card's folders the first time), starts the TRS-80 and runs it in
 * z80_run() for ever.
 *
 * SDLTRS never returns from z80_run(): it looks for SDL events once a
 * TRS-80 timer tick and waits in SDL_Delay() to keep to real time. Those
 * calls (sdl_shim.c) come here: bmtrs80_poll() shows SDLTRS's screen when
 * it has changed, plays its sound, reads the keyboard, mouse and
 * joysticks, opens the menu (F12) and does the web UI's requests.
 *
 * Settings: SDLTRS's (the model, the disks, its other options) are in
 * bmtrs80.t8c, which SDLTRS's menu (F7) and BMTRS80's write; BMTRS80's own
 * (video, sound, network, the joystick) in bmtrs80.cfg, both in the card's
 * root.
 *
 * This file is part of BMTRS80, a bare metal TRS-80 emulator for the
 * Raspberry Pi. See LICENSE for licensing details.
 */

#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/stat.h>
#include <unistd.h>

#include "SDL.h"
#include "trs.h"
#include "trs_cassette.h"
#include "trs_clones.h"
#include "trs_disk.h"
#include "trs_memory.h"
#include "trs_sdl_gui.h"
#include "trs_state_save.h"
#include "z80.h"

#include "../host.h"
#include "bmtrs80.h"
#include "osd.h"
#include "profiles.h"
#include "screen_capture.h"
#include "webjob.h"
#include "../update/update.h"

/* ---- Settings ---------------------------------------------------------------- */

const char *bmtrs80_sd_root(void)
{
	return host_option("root", "/");
}

void bmtrs80_card_path(char *path, unsigned size, const char *dir, const char *name)
{
	const char *root = bmtrs80_sd_root();
	size_t len = strlen(root);
	snprintf(path, size, "%s%s%s%s%s", root, len > 0 && root[len - 1] == '/' ? "" : "/",
	         dir, dir[0] ? "/" : "", name);
}

int bmtrs80_setting_on(const char *name, int default_value)
{
	const char *value = bmtrs80_option(name, NULL);
	if (value == NULL || *value == '\0')
		return default_value;
	return strcmp(value, "1") == 0 || strcmp(value, "on") == 0
	    || strcmp(value, "yes") == 0 || strcmp(value, "true") == 0;
}

void bmtrs80_save_setting(const char *name, const char *value)
{
	if (!bmtrs80_option_save(name, value))
		printf("BMTRS80: cannot save %s= in bmtrs80.cfg\n", name);
}

/* ---- Video ------------------------------------------------------------------- */

/* The TRS-80's monitor: 60 Hz (an American TRS-80's mains rate). */
#define TRS80_RATE 60.0

static uint16_t *fb_pixels;
static int fb_pitch_px;
static int osd_view;
static int updating;            /* the updater's screen (src/update/) */

static double refresh_rate = 60.0;
static double machine_rate;     /* the rate the mode was set for */

uint16_t *bmtrs80_framebuffer(int *pitch_px)
{
	*pitch_px = fb_pitch_px;
	return fb_pixels;
}

static void apply_view(void)
{
	int w, h;
	double aspect;
	if (updating) {
		host_video_set_view(0, 0, 640, 480, 640.0 / 480.0);
		return;
	}
	if (osd_view) {
		host_video_set_view(0, 0, 640, 460, 640.0 / 460.0);
		return;
	}
	bmtrs80_screen_view(&w, &h, &aspect);
	host_video_set_view(0, 0, w, h, aspect * host_option_double("aspect", 1.0));
}

void bmtrs80_osd_view(int on)
{
	osd_view = on;
	apply_view();
	if (!on)
		bmtrs80_screen_copy(TRUE);
}

static void clear_framebuffer(void)
{
	int y;
	for (y = 0; y < BMTRS80_FB_H; y++)
		memset(fb_pixels + y * fb_pitch_px, 0, BMTRS80_FB_W * 2);
}

static void measure_refresh_rate(void)
{
	enum { SKIP = 3, COUNT = 20 };
	double start = 0.0, rate;
	int i;
	for (i = 0; i < SKIP + COUNT; i++) {
		host_video_present(TRUE);
		if (i == SKIP - 1)
			start = host_time();
	}
	rate = COUNT / (host_time() - start);
	if (rate > 20.0 && rate < 250.0)
		refresh_rate = rate;
	printf("BMTRS80: display refresh rate %.3f Hz\n", refresh_rate);
}

/* Where the host can set the video mode (the Pi 4 and 5), the display is
   set to the TRS-80's 60 Hz. */
static void match_display_rate(void)
{
	if (machine_rate == TRS80_RATE)
		return;
	machine_rate = TRS80_RATE;
	if (host_display_match_rate(TRS80_RATE))
		measure_refresh_rate();
}

double bmtrs80_refresh_rate(void)
{
	return refresh_rate;
}

/* SDLTRS keeps to the Pi's clock itself; the picture is shown as soon as
   it is drawn, not locked to the display. */
int bmtrs80_vsync_locked(void)
{
	return FALSE;
}

void bmtrs80_video_settings_changed(void)
{
	if (fb_pixels == NULL)
		return;
	clear_framebuffer();
	apply_view();
	bmtrs80_screen_copy(TRUE);
}

void bmtrs80_display_mode_changed(void)
{
	machine_rate = 0.0;
	match_display_rate();
	bmtrs80_sound_open();
	apply_view();
}

/* ---- Machine ------------------------------------------------------------- */

static char config_path[300];

/* trs_sdl_keyboard.c */
extern void trs_xlate_keysym(int keysym);

/* A Model I with its Expansion Interface's disk controller tries to start
   from the disk in drive :0, and without one waits for ever, with a blank
   screen, unless Break is held as it starts; a Model III or 4 with its
   disk controller asks "Diskette?" and waits. So when there is no disk
   there, Break is held for it for a second, and it goes to BASIC (the
   Model III and 4 ask "Cass?" first). The 4P's boot ROM has no BASIC to go
   to: it is left to say there is no disk. */
static double break_until;

static void hold_break_if_no_disk(void)
{
	if (trs_model > 4 || !trs_disk_controller || trs_disk_getfilename(0) == NULL
	    || trs_disk_getfilename(0)[0] != '\0')
		return;
	trs_xlate_keysym(0x1b);
	break_until = host_time() + 1.0;
}

static void release_break(void)
{
	if (break_until != 0.0 && host_time() >= break_until) {
		break_until = 0.0;
		trs_xlate_keysym(0x10000 | 0x1b);
	}
}

/* Each model's own disk operating system, which goes in drive :0 when
   it is empty (or holds another model's): LDOS 5.3.1 for the Model I and
   III, and for the Model 4 in its Model III mode, where most TRS-80
   software (Model I and III games, their disks) runs; LS-DOS 6.3.1 for the
   4P (and the Model 4 without LDOS), which can't read those disks. Roy Soltoff and William Schroeder
   let anyone redistribute them (Tim Mann's site): the LDOS disks are on
   the release card, LS-DOS isn't (its disk also has Microsoft's BASIC). */
static const char *const dos_disks[] = {"ld1-531.dsk", "ld3-531.dsk", "ld4-631.dsk"};

static int is_dos_disk(const char *path)
{
	const char *base = strrchr(path, '/');
	unsigned i;
	base = base ? base + 1 : path;
	for (i = 0; i < sizeof dos_disks / sizeof dos_disks[0]; i++)
		if (strcasecmp(base, dos_disks[i]) == 0)
			return TRUE;
	return FALSE;
}

/* Puts the model's DOS in drive :0 if it is empty, or, when the model has
   just changed (CHANGED), holds another model's DOS. */
static void insert_model_dos(int changed)
{
	const char *choices[2] = {NULL, NULL};
	const char *in = trs_disk_getfilename(0);
	char path[300];
	unsigned i;
	if (!trs_disk_controller || !bmtrs80_auto_dos())
		return;
	if (in != NULL && in[0] != '\0' && !(changed && is_dos_disk(in)))
		return;
	switch (trs_model) {
	case 1: choices[0] = dos_disks[0]; break;
	case 3: choices[0] = dos_disks[1]; break;
	case 4: choices[0] = dos_disks[1]; choices[1] = dos_disks[2]; break;
	case 5: choices[0] = dos_disks[2]; break;
	}
	for (i = 0; i < 2 && choices[i] != NULL; i++) {
		bmtrs80_card_path(path, sizeof path, "disks", choices[i]);
		if (access(path, R_OK) == 0) {
			if (in == NULL || strcmp(in, path) != 0) {
				printf("BMTRS80: %s in drive :0\n", path);
				trs_disk_insert(0, path);
			}
			return;
		}
	}
	/* None for this model: another model's DOS wouldn't start it. */
	if (in != NULL && in[0] != '\0') {
		printf("BMTRS80: no DOS for the %s on the card; drive :0 emptied\n",
		       bmtrs80_model_name(trs_model));
		trs_disk_insert(0, "");
	}
}

int bmtrs80_auto_dos(void)
{
	return bmtrs80_setting_on("auto_dos", TRUE);
}

void bmtrs80_set_auto_dos(int on)
{
	bmtrs80_save_setting("auto_dos", on ? "1" : "0");
}

static void power_on(void)
{
	trs_reset(1);
	hold_break_if_no_disk();
}

const char *bmtrs80_model_name(int model)
{
	switch (model) {
	case 1: return "Model I";
	case 3: return "Model III";
	case 4: return "Model 4";
	case 5: return "Model 4P";
	}
	return "?";
}

int bmtrs80_model(void)
{
	return trs_model;
}

const char *bmtrs80_machine_text(void)
{
	static char text[64];
	if (trs_clones.model != 0 && trs_clones.name != NULL)
		snprintf(text, sizeof text, "%s", trs_clones.name);
	else
		snprintf(text, sizeof text, "TRS-80 %s", bmtrs80_model_name(trs_model));
	return text;
}

void bmtrs80_set_model(int model)
{
	if (model != 1 && model != 3 && model != 4 && model != 5)
		return;
	printf("BMTRS80: %s\n", bmtrs80_model_name(model));
	trs_model = model;
	insert_model_dos(TRUE);
	power_on();
	trs_screen_refresh();
}

void bmtrs80_start_basic(void)
{
	printf("BMTRS80: starting in BASIC\n");
	bmtrs80_release_keys();
	trs_disk_insert(0, "");
	power_on();
}

void bmtrs80_reset(int cold)
{
	bmtrs80_release_keys();
	if (cold)
		power_on();
	else
		trs_reset(0);
}

const char *bmtrs80_disk(int drive)
{
	const char *name = trs_disk_getfilename(drive);
	return name != NULL ? name : "";
}

int bmtrs80_set_disk(int drive, const char *path)
{
	struct stat st;
	if (drive < 0 || drive >= BMTRS80_DRIVES)
		return -1;
	if (path == NULL) {
		trs_disk_insert(drive, "");
		return 0;
	}
	if (stat(path, &st) != 0 || S_ISDIR(st.st_mode))
		return -1;
	trs_disk_insert(drive, path);
	return bmtrs80_disk(drive)[0] != '\0' ? 0 : -1;
}

int bmtrs80_run_cmd(const char *path)
{
	return trs_load_cmd(path) == 0 ? 0 : -1;
}

int bmtrs80_set_cassette(const char *path)
{
	struct stat st;
	if (path == NULL) {
		trs_cassette_insert("");
		return 0;
	}
	if (stat(path, &st) != 0 || S_ISDIR(st.st_mode))
		return -1;
	trs_cassette_insert(path);
	return 0;
}

void bmtrs80_sdltrs_menu(void)
{
	bmtrs80_release_keys();
	bmtrs80_osd_view(FALSE);
	gui_function(GUI);
	trs_screen_refresh();
	bmtrs80_screen_copy(TRUE);
}

const char *bmtrs80_cassette(void)
{
	const char *name = trs_cassette_getfilename();
	return name != NULL ? name : "";
}

int bmtrs80_write_t8c(const char *path)
{
	return trs_write_config_file(path) == 0;
}

int bmtrs80_save_sdltrs_settings(void)
{
	return bmtrs80_write_t8c(config_path) ? 0 : -1;
}

void bmtrs80_t8c_changed(void)
{
	bmtrs80_t8c_path(config_path, sizeof config_path);
	/* SDLTRS's own menu writes there too. */
	snprintf(trs_config_file, FILENAME_MAX, "%s", config_path);
}

int bmtrs80_turbo(void)
{
	return turbo_mode;
}

void bmtrs80_set_turbo(int on)
{
	trs_timer_mode(on != 0);
}

static void state_file(int n, char *path, size_t size)
{
	char name[24];
	snprintf(name, sizeof name, "state%d.t8s", n);
	bmtrs80_card_path(path, (unsigned) size, "states", name);
}

int bmtrs80_state_exists(int n)
{
	char path[300];
	struct stat st;
	state_file(n, path, sizeof path);
	return stat(path, &st) == 0;
}

int bmtrs80_save_state(int n)
{
	char path[300], dir[300];
	struct stat st;
	bmtrs80_card_path(dir, sizeof dir, "states", "");
	mkdir(dir, 0777);
	state_file(n, path, sizeof path);
	printf("BMTRS80: saving %s\n", path);
	if (trs_state_save(path) != 0 || stat(path, &st) != 0 || st.st_size == 0) {
		unlink(path);
		return -1;
	}
	return 0;
}

int bmtrs80_load_state(int n)
{
	char path[300];
	state_file(n, path, sizeof path);
	printf("BMTRS80: loading %s\n", path);
	bmtrs80_release_keys();
	if (trs_state_load(path) != 0)
		return -1;
	trs_screen_init(1);
	trs_screen_refresh();
	return 0;
}

/* The TRS-80's screen as text, a line each row (for the PC simulator's
   tests): what is in its video memory, 64x16 or 80x24. Graphics blocks
   are '#'. */
void bmtrs80_screen_text(char *out, size_t size)
{
	int cols = text80x24 ? 80 : 64, rows = text80x24 ? 24 : 16, r, c, k;
	const Uint8 *video = NULL;
	size_t at = 0;
	/* SDLTRS's video memory from its start, whichever 1K page of it the
	   TRS-80 has at 0x3c00 (the Model 4's 64x16 mode shows either). */
	for (k = 2048; k >= 0 && video == NULL; k -= 1024)
		video = mem_video_page_addr(0x3c00 - k);
	if (video == NULL) {
		out[0] = '\0';
		return;
	}
	for (r = 0; r < rows && at + cols + 2 < size; r++) {
		for (c = 0; c < cols; c++) {
			int ch = video[r * cols + c];
			if (ch >= 0x80)
				ch = '#';
			else if (ch < 0x20)
				ch += 0x40;
			out[at++] = (char) ch;
		}
		while (at > 0 && out[at - 1] == ' ')
			at--;
		out[at++] = '\n';
	}
	out[at] = '\0';
}

/* ---- Speed --------------------------------------------------------------- */

static int speed_percent = 100;

int bmtrs80_speed_percent(void)
{
	return speed_percent;
}

/* ---- Disk activity -------------------------------------------------------- */

/* SDLTRS's own disk lights (its "led" option), at the screen's bottom. */
int bmtrs80_disk_activity(void)
{
	return trs_show_led;
}

void bmtrs80_set_disk_activity(int on)
{
	trs_show_led = on != 0;
	trs_screen_init(1);
	trs_screen_refresh();
}

/* ---- Files ---------------------------------------------------------------- */

/* SDLTRS writes to the disk images as the TRS-80 does; the Pi can be
   switched off at any time, so everything is pushed out to the card once a
   second. */
static void sync_files(void)
{
	int fd;
	fflush(NULL);
	for (fd = 3; fd < 30; fd++)
		fsync(fd);
}

/* ---- Starting a file ------------------------------------------------------ */

static int has_ext(const char *path, const char *ext)
{
	const char *dot = strrchr(path, '.');
	return dot != NULL && strcasecmp(dot, ext) == 0;
}

/* The web UI's "start this file": a disk goes in drive :0 and the TRS-80
   starts from it; a program is run; a cassette goes in the recorder; a
   saved state is loaded. */
static void autostart(const char *path)
{
	static char buf[620];
	/* A file on a USB stick goes in as the card's folder for the stick
	   ("/USB:/x.dsk", fswrap.c), as the menu has it. */
	path = bmtrs80_menu_path(path, buf, sizeof buf);
	printf("Web UI: starting %s\n", path);
	if (has_ext(path, ".dsk") || has_ext(path, ".dmk") || has_ext(path, ".jv1")
	    || has_ext(path, ".jv3")) {
		if (bmtrs80_set_disk(0, path) != 0) {
			osd_notify("Cannot open that disk image");
			return;
		}
		bmtrs80_reset(TRUE);
		osd_notify("Starting from the disk in drive :0");
		return;
	}
	if (has_ext(path, ".cmd")) {
		if (bmtrs80_run_cmd(path) != 0)
			osd_notify("That isn't a TRS-80 program");
		return;
	}
	if (has_ext(path, ".cas") || has_ext(path, ".cpt") || has_ext(path, ".wav")) {
		if (bmtrs80_set_cassette(path) != 0)
			osd_notify("Cannot open that cassette");
		else
			osd_notify("The cassette is in: CLOAD it");
		return;
	}
	if (has_ext(path, ".t8s")) {
		if (trs_state_load(path) != 0)
			osd_notify("That state can't be loaded");
		else
			trs_screen_init(1);
		return;
	}
	printf("Web UI: %s is not a disk, program, cassette or state\n", path);
	osd_notify("Only disks, programs, cassettes and states can be started");
}

/* ---- Requests from the web UI ------------------------------------------ */

static volatile int request_power = -1;   /* 0 reboot, 1 power off */
static volatile int request_coldstart = FALSE;
static char autostart_path[600];
static volatile int request_autostart = FALSE;

void bmtrs80_request_power(int power_off)
{
	request_power = power_off ? 1 : 0;
}

/* Called by the web UI. */
void bmtrs80_request_coldstart(void)
{
	request_coldstart = TRUE;
}

/* Called by the web UI ("start this file"), on core 0: the emulator takes
   it up when SDLTRS next looks for events (handle_requests()). One at a
   time. */
void emu_autostart_interrupt(const char *path)
{
	if (request_autostart)
		return;
	snprintf(autostart_path, sizeof autostart_path, "%s", path);
	__sync_synchronize();
	request_autostart = TRUE;
}

int bmtrs80_pending_requests(void)
{
	return request_power >= 0 || request_coldstart || request_autostart
	       || bmtrs80_job_pending();
}

static void power(int off)
{
	printf("%s\n", off ? "Shutting down" : "Rebooting");
	sync_files();
	if (off)
		host_power_off();
	else
		host_reboot();
}

static void handle_requests(void)
{
	if (request_autostart) {
		__sync_synchronize();
		autostart(autostart_path);
		request_autostart = FALSE;
	}
	if (request_coldstart) {
		request_coldstart = FALSE;
		printf("Web UI: restart\n");
		bmtrs80_reset(TRUE);
	}
	bmtrs80_do_jobs(JOBS_RUNNING);
	if (request_power >= 0) {
		int off = request_power;
		request_power = -1;
		power(off);
	}
}

/* The updater takes the screen, or gives it back. */
void bmtrs80_updating(int on)
{
	updating = on;
	clear_framebuffer();
	apply_view();
}

static double last_sync_time;

void bmtrs80_idle(void)
{
	double now = host_time();
	if (updating) {
		bmtrs80_refuse_captures();
		bmtrs80_do_jobs(JOBS_UPDATING);
		if (request_power >= 0)
			power(request_power);
		return;
	}
	bmtrs80_feed_silence();
	if (now - last_sync_time >= 1.0) {
		last_sync_time = now;
		sync_files();
		bmtrs80_check_usb_sticks();
	}
	bmtrs80_refuse_captures();
	bmtrs80_do_jobs(JOBS_MENU);
	if (request_power >= 0)
		handle_requests();
}

/* SDLTRS's Quit (its menu, F7), and its fatal errors, call exit(). On
   the Pi there is nothing to go back to: the kernel is linked with
   --wrap=exit, and it reboots, as Reboot in the menu does. */
#ifndef BMTRS80_HOST_LIBC
void __wrap_exit(int status)
{
	printf("BMTRS80: SDLTRS stopped (%d)\n", status);
	power(0);
	for (;;)
		host_sleep_us(1000000);
}
#endif

/* ---- The emulator's hooks ------------------------------------------------ */

static void show_network_address(void)
{
	static int shown;
	char address[32];
	if (shown || !bmtrs80_setting_on("webui", TRUE))
		return;
	if (host_network_address(address, sizeof(address))) {
		char text[64];
		snprintf(text, sizeof(text), "Web UI: http://%s/", address);
		osd_notify(text);
		shown = TRUE;
	}
}

static int in_menu;
static int pace_restart = TRUE;   /* keep_to_real_time() starts counting again */
static double last_second;
static tstate_t t_at_second;

static void open_menu(void)
{
	in_menu = TRUE;
	bmtrs80_release_keys();
	bmtrs80_menu();
	in_menu = FALSE;
	pace_restart = TRUE;
	apply_view();
	trs_screen_refresh();
	bmtrs80_screen_copy(TRUE);
	last_second = host_time();
	t_at_second = z80_state.t_count;
}

/* The picture and the sound, at most every few milliseconds. */
static void show(void)
{
	static double last;
	double now = host_time();
	if (now - last < 0.004)
		return;
	last = now;
	bmtrs80_sound_frame();
	if (!osd_view) {
		int w, h;
		double aspect;
		bmtrs80_screen_copy(FALSE);
		bmtrs80_screen_view(&w, &h, &aspect);
		if (osd_draw_notification(fb_pixels, fb_pitch_px, w, h))
			bmtrs80_screen_dirty_bottom();
	}
	host_video_present(FALSE);
}

/* The SD card and USB sticks, every 10 s in which they were read or written
   (circle_fatfs_sectorcache_patch.diff; not in the PC simulator). The TRS-80
   waits for each read and write, and a small write takes a card about as
   long as a much bigger one, so those of one sector are counted. The log's
   own few writes don't make a line by themselves, or it would never stop.
   From BMAtariST. */
#ifndef BMTRS80_HOST_LIBC
void fatfs_disk_stats(unsigned long long stats[9]);

static void report_card(double now)
{
	static unsigned long long last[9];
	static double since;
	static int slowest_second = 1000;
	unsigned long long total[9], d[9];
	int i;
	if (speed_percent > 0 && speed_percent < slowest_second)
		slowest_second = speed_percent;
	if (now - since < 10.0)
		return;
	fatfs_disk_stats(total);
	for (i = 0; i < 9; i++) {
		d[i] = total[i] - last[i];
		last[i] = total[i];
	}
	if (d[2] != 0 || d[4] > 10)
		printf("card: %llu reads (%llu cached), %llu KB in %.2f s; "
		       "%llu writes (%llu of one sector), %llu KB in %.2f s, slowest %.0f ms; "
		       "TRS-80 at %d%% or more\n",
		       d[0], d[1], d[2] / 2, d[3] / 1e6,
		       d[4], d[5], d[6] / 2, d[7] / 1e6, total[8] / 1e3, slowest_second);
	since = now;
	slowest_second = 1000;
}
#else
static void report_card(double now)
{
	(void) now;
}
#endif

static void once_a_second(void)
{
	double now = host_time();
	if (now - last_second < 1.0)
		return;
	if (z80_state.clockMHz > 0.0f && !in_menu) {
		double t = (double) (z80_state.t_count - t_at_second);
		speed_percent = (int) (t / (now - last_second) / (z80_state.clockMHz * 1e6) * 100.0
		                       + 0.5);
	}
	if (getenv("BMTRS80_DEBUG_PC"))
		printf("BMTRS80: PC %04x speed %d%% model %d\n", Z80_PC, speed_percent, trs_model);
	/* For the log: how fast it runs, every 10 seconds. */
	{
		static int seconds;
		if (++seconds % 10 == 0 && !in_menu)
			printf("BMTRS80: speed %d%% (%.2f MHz, %d Hz timer%s)\n", speed_percent,
			       z80_state.clockMHz, timer_hz, turbo_mode ? ", turbo" : "");
	}
	last_second = now;
	t_at_second = z80_state.t_count;
	match_display_rate();
	sync_files();
	report_card(now);
	bmtrs80_check_usb_sticks();
	show_network_address();
}

static int menu_pending;

/* SDLTRS's timer: when a Model 4 changes speed (port 0xEC: 4 MHz with a
   60 Hz timer for its own software, 2 MHz and 30 Hz in its Model III
   mode), trs_timer_speed() changes the cycles a timer tick is worth but
   not the milliseconds it waits for one (trs_timer_mode() recomputes them
   only when given a mode); and a reset (trs_timer_init()) sets them for
   the model's first speed. A Model 4 in its Model III mode then waited
   16 ms a tick instead of 33: it ran twice as fast, or as fast as the Pi
   could where a tick's work took longer than 16 ms (the Pi 4), as SDLTRS
   then thought itself behind and didn't wait at all. They are recomputed
   for the timer's rate here once a tick (its caption, a few words, comes
   with it; its turbo light is left as it is). */
static void keep_timer_in_step(void)
{
	static int last_hz;
	int led = trs_show_led;
	if (timer_hz != last_hz) {
		printf("BMTRS80: the TRS-80 runs at %.2f MHz, %d Hz timer\n", z80_state.clockMHz,
		       timer_hz);
		last_hz = timer_hz;
	}
	trs_show_led = 0;
	trs_timer_mode(turbo_mode);
	trs_show_led = led;
}

/* Keeps the TRS-80 to real time itself, by its own clock: SDLTRS waits a
   timer tick's milliseconds after each tick (trs_timer_sync_with_host()),
   but whenever the TRS-80 is reset (trs_timer_init()) those are set again
   for the model's first speed, and a Model 4's ROM then switches to its
   Model III mode's slower one before keep_timer_in_step() can see it: it
   ran at twice its speed after a reset. So when SDLTRS waits (SDL_Delay(),
   once a timer tick, where its keys and events are between ticks), the
   Z80's cycles at the clock rate it has now say how long: this waits for
   that instead of the milliseconds SDLTRS asks for. Returns FALSE where it
   can't (turbo, which is SDLTRS's to pace, or after a pause), and the
   milliseconds asked for are waited. */
static int keep_to_real_time(void)
{
	static double t0_time;
	static tstate_t t0;
	static float mhz;
	double now = host_time(), due;
	if (turbo_mode || z80_state.clockMHz <= 0.0f) {
		pace_restart = TRUE;
		return FALSE;
	}
	if (pace_restart || mhz != z80_state.clockMHz || z80_state.t_count < t0) {
		pace_restart = FALSE;
		t0_time = now;
		t0 = z80_state.t_count;
		mhz = z80_state.clockMHz;
		return FALSE;
	}
	due = t0_time + (double) (z80_state.t_count - t0) / (mhz * 1e6);
	if (now - due > 0.25 || due - now > 0.25) {
		/* Far behind (the Pi was busy) or ahead: start counting again. */
		pace_restart = TRUE;
		return FALSE;
	}
	while ((now = host_time()) < due) {
		double left = due - now;
		host_sleep_us(left > 0.002 ? 2000 : (unsigned) (left * 1e6) + 1);
		show();
	}
	return TRUE;
}

void bmtrs80_poll(int menu_ok)
{
	keep_timer_in_step();
	release_break();
	show();
	if (bmtrs80_read_input())
		menu_pending = TRUE;
	once_a_second();
	if (!osd_view && bmtrs80_do_captures())
		pace_restart = TRUE;
	if (menu_ok && !in_menu) {
		if (menu_pending) {
			menu_pending = FALSE;
			open_menu();
		}
		handle_requests();
	} else {
		bmtrs80_do_jobs(JOBS_MENU);   /* SDLTRS's menu is open */
	}
	host_yield();
}

void bmtrs80_delay(unsigned ms)
{
	if (keep_to_real_time())
		return;
	double end = host_time() + ms / 1000.0, now;
	while ((now = host_time()) < end) {
		double left = end - now;
		host_sleep_us(left > 0.002 ? 2000 : (unsigned) (left * 1e6) + 1);
		show();
	}
}

void bmtrs80_wait(void)
{
	host_sleep_us(5000);
}

/* ---- Starting ----------------------------------------------------------- */

/* The first time: SDLTRS's settings with the card's folders, the ROMs
   there, and the model there is a ROM for (the 4P, which needs none,
   without one). Its DOS goes in drive :0 (insert_model_dos()). */
static void write_first_config(void)
{
	static const char *const dirs[] = {"disks", "programs", "cassettes", "states",
	                                    "harddisks", "printer"};
	char path[300];
	FILE *f;
	unsigned i;
	int model = 5;
	for (i = 0; i < sizeof dirs / sizeof dirs[0]; i++) {
		bmtrs80_card_path(path, sizeof path, dirs[i], "");
		mkdir(path, 0777);
	}
	if (bmtrs80_have_rom(1))
		model = 1;
	f = fopen(config_path, "w");
	if (f == NULL) {
		printf("BMTRS80: cannot write %s\n", config_path);
		return;
	}
	fprintf(f, "# SDLTRS's settings for BMTRS80 (written by SDLTRS's menu, F7)\n");
	fprintf(f, "model = %s\n", model == 5 ? "4P" : "1");
	fprintf(f, "romfile1 = %s\n", bmtrs80_rom_path(1));
	fprintf(f, "romfile3 = %s\n", bmtrs80_rom_path(3));
	fprintf(f, "romfile4p = %s\n", bmtrs80_rom_path(5));
	bmtrs80_card_path(path, sizeof path, "disks", "");
	fprintf(f, "diskdir = %s\n", path);
	fprintf(f, "disksetdir = %s\n", path);
	bmtrs80_card_path(path, sizeof path, "cassettes", "");
	fprintf(f, "cassdir = %s\n", path);
	bmtrs80_card_path(path, sizeof path, "states", "");
	fprintf(f, "statedir = %s\n", path);
	bmtrs80_card_path(path, sizeof path, "harddisks", "");
	fprintf(f, "harddir = %s\n", path);
	bmtrs80_card_path(path, sizeof path, "printer", "");
	fprintf(f, "printerdir = %s\n", path);
	fclose(f);
	printf("BMTRS80: wrote %s\n", config_path);
}

void bmtrs80_main(void)
{
	char *argv[3];
	int pitch;

	if (host_video_init(BMTRS80_FB_W, BMTRS80_FB_H, &fb_pixels, &pitch) != 0) {
		printf("BMTRS80: no display\n");
		for (;;)
			host_sleep_us(1000000);
	}
	fb_pitch_px = pitch / 2;
	bmtrs80_profiles_start();
	clear_framebuffer();
	bmtrs80_screen_init(fb_pixels, fb_pitch_px);
	apply_view();
	host_display_match_rate(TRS80_RATE);
	measure_refresh_rate();
	machine_rate = TRS80_RATE;

	/* An update waiting on the card shows its screen before the TRS-80
	   starts, and reboots if it is installed (src/update/). */
	update_run_if_pending();

	bmtrs80_sound_open();
	bmtrs80_roms_prepare();

	bmtrs80_t8c_path(config_path, sizeof config_path);
	if (access(config_path, R_OK) != 0)
		write_first_config();
	argv[0] = "bmtrs80";
	argv[1] = config_path;
	argv[2] = NULL;
	trs_parse_command_line(2, argv);
	/* BMTRS80 scales the picture itself, and has no windows. */
	scale = 1;
	fullscreen = 0;
	trs_show_led = host_option_int("disk_activity", trs_show_led) != 0;

	trs_sdl_init();
	insert_model_dos(FALSE);
	power_on();
	apply_view();
	printf("BMTRS80: %s\n", bmtrs80_machine_text());
	if (bmtrs80_profiles_message()[0] != '\0')
		osd_notify(bmtrs80_profiles_message());

	last_second = host_time();
	t_at_second = z80_state.t_count;
	/* SDLTRS from here on, for ever. */
	z80_run(1);
	printf("BMTRS80: the emulator stopped\n");
	for (;;) {
		bmtrs80_poll(TRUE);
		host_sleep_us(10000);
	}
}
