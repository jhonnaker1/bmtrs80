/*
 * bmtrs80.h - shared declarations for BMTRS80's front end to SDLTRS.
 *
 * This file is part of BMTRS80, a bare metal TRS-80 emulator for the
 * Raspberry Pi. See LICENSE for licensing details.
 */

#ifndef BMTRS80_PORT_H_
#define BMTRS80_PORT_H_

#include <stddef.h>
#include <stdint.h>

#ifndef TRUE
#define TRUE 1
#endif
#ifndef FALSE
#define FALSE 0
#endif

#ifdef __cplusplus
extern "C" {
#endif

/* USB HID usage codes (keyboard page) that BMTRS80 itself uses. */
enum {
	USAGE_A = 0x04,
	USAGE_RETURN = 0x28, USAGE_ESCAPE = 0x29, USAGE_BACKSPACE = 0x2a,
	USAGE_TAB = 0x2b, USAGE_SPACE = 0x2c, USAGE_CAPS_LOCK = 0x39,
	USAGE_F1 = 0x3a, USAGE_F4 = 0x3d, USAGE_F7 = 0x40, USAGE_F8 = 0x41,
	USAGE_F9 = 0x42, USAGE_F10 = 0x43, USAGE_F11 = 0x44, USAGE_F12 = 0x45,
	USAGE_PAUSE = 0x48, USAGE_INSERT = 0x49, USAGE_HOME = 0x4a, USAGE_PAGEUP = 0x4b,
	USAGE_DELETE = 0x4c, USAGE_END = 0x4d, USAGE_PAGEDOWN = 0x4e,
	USAGE_RIGHT = 0x4f, USAGE_LEFT = 0x50, USAGE_DOWN = 0x51, USAGE_UP = 0x52,
	USAGE_KP_ENTER = 0x58, USAGE_POWER = 0x66,
	USAGE_LCTRL = 0xe0, USAGE_LSHIFT = 0xe1, USAGE_LALT = 0xe2, USAGE_LGUI = 0xe3,
	USAGE_RCTRL = 0xe4, USAGE_RSHIFT = 0xe5, USAGE_RALT = 0xe6, USAGE_RGUI = 0xe7
};

/* F12 opens the menu (as in the other BM emulators); F7 SDLTRS's own. */
#define KEY_MENU   USAGE_F12

/* ---- platform.c --------------------------------------------------------- */

void bmtrs80_main(void);
const char *bmtrs80_sd_root(void);
/* PATH in the card's DIR folder ("" for the root). */
void bmtrs80_card_path(char *path, unsigned size, const char *dir, const char *name);
/* The frame buffer shown on the display (RGB565), for the on-screen
   display. */
uint16_t *bmtrs80_framebuffer(int *pitch_px);
/* Shows the on-screen display's 640x460 area (TRUE) or the emulator's
   picture (FALSE). */
void bmtrs80_osd_view(int on);
/* The updater's 640x480 screen (src/update/update_host.c), before SDLTRS
   starts: only its own keys, and a reboot from the web UI. */
void bmtrs80_updating(int on);
/* Called while a menu waits: keeps sound fed and runs network requests. */
void bmtrs80_idle(void);
double bmtrs80_refresh_rate(void);
int bmtrs80_vsync_locked(void);
void bmtrs80_video_settings_changed(void);
/* The display's resolution setting changed (the Pi 5). */
void bmtrs80_display_mode_changed(void);
/* Reboot or power off, closing files first. */
void bmtrs80_request_power(int power_off);
/* Web UI requests waiting to be done; menus close for them. */
int bmtrs80_pending_requests(void);
/* The machine emulated: "TRS-80 Model 4". */
const char *bmtrs80_machine_text(void);
/* How fast the emulation runs, in percent of the real machine's speed,
   over the last second or so. */
int bmtrs80_speed_percent(void);
/* The disk activity line (disk_activity): on or off. */
int bmtrs80_disk_activity(void);
void bmtrs80_set_disk_activity(int on);
/* Settings in bmtrs80.cfg. */
int bmtrs80_setting_on(const char *name, int default_value);
void bmtrs80_save_setting(const char *name, const char *value);

/* The emulator's hooks, from sdl_shim.c. SDLTRS runs inside z80_run() for
   ever and looks for events once a TRS-80 timer tick (40 times a second
   on a Model I, 30 on a Model III or 4), and waits in SDL_Delay() to keep
   to real time, or in SDL_WaitEvent() in its own menus.
   bmtrs80_poll(): shows SDLTRS's screen if it changed, plays its sound,
   reads the keyboard, mouse and joysticks into events, does the web UI's
   requests, and opens the menu for F12 when MENU_OK (not inside SDLTRS's
   own menus). bmtrs80_delay(): waits MS milliseconds, doing the same.
   bmtrs80_wait(): a short wait while SDLTRS waits for an event. */
void bmtrs80_poll(int menu_ok);
void bmtrs80_delay(unsigned ms);
void bmtrs80_wait(void);

/* The model (1, 3, 4 or 5 for the 4P), as SDLTRS numbers them; the
   TRS-80 starts afresh with it. */
int bmtrs80_model(void);
void bmtrs80_set_model(int model);
const char *bmtrs80_model_name(int model);
/* Whether the model's DOS goes in drive :0 by itself when it is empty
   (auto_dos= in bmtrs80.cfg; the Disks menu). */
int bmtrs80_auto_dos(void);
void bmtrs80_set_auto_dos(int on);
/* Takes the disk out of drive :0 and switches the TRS-80 off and on: the
   Model I, III and 4 go to BASIC (the 4P has none). */
void bmtrs80_start_basic(void);
/* Resets the TRS-80: the reset button, or switching it off and on. */
void bmtrs80_reset(int power_on);
/* The floppy drives: a disk image in drive N (0-3), or NULL to take it
   out. Returns 0, or -1. */
#define BMTRS80_DRIVES 4
int bmtrs80_set_disk(int drive, const char *path);
/* The disk in drive N, or "". */
const char *bmtrs80_disk(int drive);
/* Loads a program (.cmd) into memory and runs it. Returns 0, or -1. */
int bmtrs80_run_cmd(const char *path);
/* A cassette (.cas, .cpt, .wav) in the recorder, or NULL to take it out. */
int bmtrs80_set_cassette(const char *path);
/* The cassette in it ("" for none). */
const char *bmtrs80_cassette(void);
/* SDLTRS's settings as they are now, written to PATH; FALSE if they can't
   be. */
int bmtrs80_write_t8c(const char *path);
/* Another profile runs (profiles.c): its bmtrs80.t8c is the one kept. */
void bmtrs80_t8c_changed(void);
/* SDLTRS's own menu (F7), from BMTRS80's. */
void bmtrs80_sdltrs_menu(void);
/* Saves SDLTRS's settings (the model, the disks...) in bmtrs80.t8c.
   Returns 0, or -1. */
int bmtrs80_save_sdltrs_settings(void);
/* SDLTRS's turbo (as fast as the Pi can run it). */
int bmtrs80_turbo(void);
void bmtrs80_set_turbo(int on);
/* Saved states: N 0-9 in the card's states folder. */
int bmtrs80_save_state(int n);
int bmtrs80_load_state(int n);
int bmtrs80_state_exists(int n);

/* usbsticks.c: the USB sticks as the folders USB:, USB2: and USB3: in the
   card's top folder. bmtrs80_usb_path() writes the stick's own path for
   one in those folders ("/USB:/x.dsk" is "USB:/x.dsk") and returns the
   stick (0-2), or -1 for a path that isn't in them;
   bmtrs80_usb_stick_of() is the stick a disk's path is on, or -1;
   bmtrs80_usb_is_card_root() is whether a folder is the card's top one;
   bmtrs80_usb_folder(i) the folder of the i-th stick plugged in, or NULL.
   bmtrs80_check_usb_sticks(), once a second, takes out the disks on a
   stick pulled out. */
int bmtrs80_usb_path(const char *path, char *out, size_t size);
int bmtrs80_usb_stick_of(const char *path);
/* A path as the web UI has it ("SD:/disks/x.dsk", "USB:/x.dsk") as the menu
   has it ("/disks/x.dsk", "/USB:/x.dsk"); BUF holds it when it is changed. */
const char *bmtrs80_menu_path(const char *path, char *buf, size_t size);
int bmtrs80_usb_is_card_root(const char *path);
const char *bmtrs80_usb_folder(int i);
void bmtrs80_check_usb_sticks(void);

/* ---- roms.c --------------------------------------------------------------- */

/* Makes SDLTRS's ROM files (level2.rom, model3.rom) from the ROM chips'
   dumps in the roms folder, under MAME's names, if they aren't there. */
void bmtrs80_roms_prepare(void);
/* The ROM file a model starts with, in the roms folder, and whether it is
   there (without it SDLTRS starts its own stand-in: a message for the
   Model I, III and 4, Peter Cervasio's free boot ROM for the 4P). */
const char *bmtrs80_rom_path(int model);
int bmtrs80_have_rom(int model);

/* ---- audio.c ---------------------------------------------------------------- */

/* Opens the sound output; returns the rate in use (0 for none). */
unsigned bmtrs80_sound_open(void);
unsigned bmtrs80_sound_rate(void);
void bmtrs80_feed_silence(void);
/* Plays the sound SDLTRS made since the last call. */
void bmtrs80_sound_frame(void);
/* The sound volume, 0-100 (kept in bmtrs80.cfg). */
int bmtrs80_volume(void);
void bmtrs80_set_volume(int volume);

/* ---- screen.c ---------------------------------------------------------------- */

/* The frame buffer's size: big enough for SDLTRS's biggest screen at
   scale 1 with its border, and for the menu. */
#define BMTRS80_FB_W 800
#define BMTRS80_FB_H 600

/* Sets up the frame buffer: RGB565, BMTRS80_FB_W x BMTRS80_FB_H. */
void bmtrs80_screen_init(uint16_t *pixels, int pitch_px);
/* Copies SDLTRS's screen to the frame buffer, if it changed (or FORCE).
   Returns TRUE if it was copied. */
int bmtrs80_screen_copy(int force);
/* The picture's size, and the display's aspect ratio for it. */
void bmtrs80_screen_view(int *w, int *h, double *aspect);
/* Lines at the bottom of the picture the notification and disk light are
   drawn over: they are copied again each frame. */
void bmtrs80_screen_dirty_bottom(void);
/* The monitor's colour (palette=): see screen.c. */
#define BMTRS80_PALETTES 4
int bmtrs80_palette(void);
void bmtrs80_set_palette(int palette);
const char *bmtrs80_palette_name(int palette);
/* From sdl_shim.c: SDLTRS's screen surface was made or resized
   (SDL_SetVideoMode()), drawn on, or is to be shown (SDL_UpdateRect()). */
struct SDL_Surface;
void bmtrs80_screen_resized(struct SDL_Surface *screen);
void bmtrs80_screen_touched(struct SDL_Surface *surface);
void bmtrs80_screen_updated(void);

/* ---- sdl_shim.c ---------------------------------------------------------- */

/* A key (USB HID usage) pressed or released, as an SDL event for SDLTRS.
   Returns FALSE for a key SDL has no name for. */
int bmtrs80_sdl_key(int usage, int pressed);
/* The mouse moved (DX, DY) with BUTTONS held (host.h's bits). */
void bmtrs80_sdl_mouse(int dx, int dy, int buttons);
/* Throws away the events SDLTRS hasn't read (after the menu). */
void bmtrs80_events_clear(void);
/* SDLTRS's sound: its rate and channels, or FALSE if none is playing; and
   FRAMES frames of it, as 16 bit samples. */
int bmtrs80_sdl_audio(int *rate, int *channels);
void bmtrs80_sdl_audio_pull(int16_t *out, int frames);

/* ---- input.c --------------------------------------------------------- */

/* Reads the keyboard, mouse, gamepads and GPIO joysticks into SDLTRS.
   Returns TRUE if the menu should open. */
int bmtrs80_read_input(void);
/* Releases every key held (before a menu opens). */
void bmtrs80_release_keys(void);
/* Where the TRS-80's joystick (an Alpha Products one, SDLTRS's numeric
   keypad joystick) comes from. */
enum {
	JOY_NONE, JOY_PAD1, JOY_PAD2, JOY_GPIO1, JOY_GPIO2, JOY_SOURCES
};
int bmtrs80_joystick_source(void);
void bmtrs80_set_joystick_source(int source);
const char *bmtrs80_joystick_source_name(int source);

/* ---- statusbar.c --------------------------------------------------------- */

/* Draws the disk activity line (while the TRS-80 uses a disk) over the
   picture. */
void bmtrs80_draw_disk_activity(uint16_t *fb, int pitch_px, int w, int h);

/* ---- menu.c ---------------------------------------------------------------- */

void bmtrs80_menu(void);

#ifdef __cplusplus
}
#endif

#endif /* BMTRS80_PORT_H_ */
