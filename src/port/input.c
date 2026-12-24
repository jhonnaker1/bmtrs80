/*
 * input.c - the keyboard, mouse and joysticks into SDLTRS, for BMTRS80.
 *
 * The keys pressed go to SDLTRS as SDL key events (sdl_shim.c), where its
 * own keyboard code makes them the TRS-80's: its keys are where an
 * American keyboard has them, and SDLTRS's function keys (F1 to F4, the
 * TRS-80's Clear and Break) work as in SDLTRS. F7 opens SDLTRS's own menu
 * for disks, models and its other settings.
 *
 * Some of SDLTRS's keys aren't for a Pi without a desktop: F8 (quit), F9
 * (full screen) and Pause go nowhere. F12 and the power key, a gamepad's
 * Home button or Select and Start together are BMTRS80's: they ask for its
 * menu (or to switch off). Shift+F12 saves a screen capture.
 *
 * The joystick: SDLTRS emulates an Alpha Products joystick, which a USB
 * gamepad or a GPIO joystick (joystick=) moves, as SDL's joystick hat and
 * button would in SDLTRS (the numeric keypad's keys move it too: 8 up, 2
 * down, 4 left, 6 right, 0 fire). A gamepad's other buttons: X is Space, Y
 * and Start Enter.
 *
 * The mouse: SDLTRS's emulated mouse (for the programs that drive one
 * through its xtrsmous driver).
 *
 * This file is part of BMTRS80, a bare metal TRS-80 emulator for the
 * Raspberry Pi. See LICENSE for licensing details.
 */

#include <stdio.h>
#include <string.h>

#include "../host.h"
#include "bmtrs80.h"
#include "profiles.h"
#include "screen_capture.h"

/* trs_sdl_keyboard.c */
extern void trs_xlate_keysym(int keysym);
extern void trs_joy_button_down(void);
extern void trs_joy_button_up(void);
extern void trs_joy_hat(unsigned char value);

/* Past a quarter of the range a stick counts as a direction. */
#define STICK_LOW  (32768 - 8192)
#define STICK_HIGH (32768 + 8192)

static const char *const source_names[JOY_SOURCES] = {
	"None", "USB Gamepad 1", "USB Gamepad 2", "GPIO Joystick 1", "GPIO Joystick 2"
};
static const char *const source_values[JOY_SOURCES] = {
	"none", "pad1", "pad2", "gpio1", "gpio2"
};

static int source = -1;

const char *bmtrs80_joystick_source_name(int s)
{
	return s >= 0 && s < JOY_SOURCES ? source_names[s] : "";
}

int bmtrs80_joystick_source(void)
{
	if (source < 0) {
		const char *value = bmtrs80_option("joystick", "pad1");
		int s;
		source = JOY_PAD1;
		for (s = 0; s < JOY_SOURCES; s++)
			if (strcmp(value, source_values[s]) == 0)
				source = s;
	}
	return source;
}

void bmtrs80_set_joystick_source(int s)
{
	if (s < 0 || s >= JOY_SOURCES)
		return;
	source = s;
	bmtrs80_save_setting("joystick", source_values[s]);
}

static int menu_requested;

/* Keys held, so they can be let go before the menu opens. */
static unsigned char held[256];

static void keyboard(void)
{
	int usage, pressed;
	while (host_key_event(&usage, &pressed)) {
		/* The power key: Shut Down (the Pi 400 sends it for Fn+F10). */
		if (usage == USAGE_POWER) {
			if (pressed)
				bmtrs80_request_power(1);
			continue;
		}
		if (usage == KEY_MENU) {
			if (pressed && (host_key_modifiers() & 0x22))   /* a Shift key */
				bmtrs80_capture_key();
			else if (pressed)
				menu_requested = TRUE;
			continue;
		}
		if (usage == USAGE_F8 || usage == USAGE_F9 || usage == USAGE_PAUSE)
			continue;
		if (usage < 0 || usage > 255)
			continue;
		if (pressed == held[usage] && !pressed)
			continue;
		held[usage] = (unsigned char) (pressed != 0);
		bmtrs80_sdl_key(usage, pressed);
	}
}

void bmtrs80_release_keys(void)
{
	int u;
	for (u = 0; u < 256; u++)
		if (held[u]) {
			held[u] = 0;
			bmtrs80_sdl_key(u, 0);
		}
}

static void mouse(void)
{
	int dx, dy, buttons;
	static int last_buttons;
	if (!host_mouse_read(&dx, &dy, &buttons))
		return;
	if (dx != 0 || dy != 0 || buttons != last_buttons)
		bmtrs80_sdl_mouse(dx, dy, buttons);
	last_buttons = buttons;
}

/* SDL's hat bits, and the fire button. */
enum { JS_UP = 1, JS_RIGHT = 2, JS_DOWN = 4, JS_LEFT = 8, JS_FIRE = 16 };

/* Gamepad buttons that are keys: SDLTRS's ASCII codes. */
static const struct {
	int bit;
	int key;
} pad_keys[] = {
	{HOST_PAD_X, ' '}, {HOST_PAD_Y, 0x0d}, {HOST_PAD_START, 0x0d},
};

static int joy_last;
static int pad_last_menu[HOST_PADS];
static int pad_last;

static void joystick(void)
{
	int s = bmtrs80_joystick_source(), bits = 0, pad_state = 0;
	unsigned k;
	if (s == JOY_PAD1 || s == JOY_PAD2) {
		int pad = s - JOY_PAD1;
		int state = host_pad_state(pad), ax = host_pad_axis(pad, 0), ay = host_pad_axis(pad, 1);
		if (state < 0)
			state = 0;
		if ((state & HOST_PAD_LEFT) || (ax >= 0 && ax < STICK_LOW))
			bits |= JS_LEFT;
		else if ((state & HOST_PAD_RIGHT) || ax > STICK_HIGH)
			bits |= JS_RIGHT;
		if ((state & HOST_PAD_UP) || (ay >= 0 && ay < STICK_LOW))
			bits |= JS_UP;
		else if ((state & HOST_PAD_DOWN) || ay > STICK_HIGH)
			bits |= JS_DOWN;
		if (state & (HOST_PAD_A | HOST_PAD_B))
			bits |= JS_FIRE;
		pad_state = state;
	} else if (s == JOY_GPIO1 || s == JOY_GPIO2) {
		int gpio = host_gpio_joystick(s - JOY_GPIO1);
		if (gpio & HOST_JOY_LEFT)
			bits |= JS_LEFT;
		if (gpio & HOST_JOY_RIGHT)
			bits |= JS_RIGHT;
		if (gpio & HOST_JOY_UP)
			bits |= JS_UP;
		if (gpio & HOST_JOY_DOWN)
			bits |= JS_DOWN;
		if (gpio & HOST_JOY_FIRE)
			bits |= JS_FIRE;
	}
	if ((bits & 15) != (joy_last & 15))
		trs_joy_hat((unsigned char) (bits & 15));
	if ((bits & JS_FIRE) && !(joy_last & JS_FIRE))
		trs_joy_button_down();
	else if (!(bits & JS_FIRE) && (joy_last & JS_FIRE))
		trs_joy_button_up();
	joy_last = bits;
	for (k = 0; k < sizeof pad_keys / sizeof pad_keys[0]; k++) {
		int down = (pad_state & pad_keys[k].bit) != 0;
		if (down != ((pad_last & pad_keys[k].bit) != 0))
			trs_xlate_keysym(down ? pad_keys[k].key : 0x10000 | pad_keys[k].key);
	}
	pad_last = pad_state;
}

static void pads(void)
{
	int pad;
	for (pad = 0; pad < HOST_PADS; pad++) {
		int state = host_pad_state(pad), menu;
		if (state < 0)
			state = 0;
		menu = (state & HOST_PAD_HOME)
		       || ((state & HOST_PAD_SELECT) && (state & HOST_PAD_START));
		if (menu && !pad_last_menu[pad])
			menu_requested = TRUE;
		pad_last_menu[pad] = menu;
	}
	joystick();
}

int bmtrs80_read_input(void)
{
	int r;
	keyboard();
	mouse();
	pads();
	r = menu_requested;
	menu_requested = FALSE;
	return r;
}
