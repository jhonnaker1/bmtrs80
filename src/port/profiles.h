/*
 * profiles.h - profiles: more than one TRS-80 on the card (profiles.c).
 *
 * This file is part of BMTRS80, a bare metal TRS-80 emulator for the
 * Raspberry Pi. See LICENSE for licensing details.
 */

#ifndef BMTRS80_PROFILES_H_
#define BMTRS80_PROFILES_H_

#include <stddef.h>

#define PROFILE_MAIN "main"
#define PROFILE_ID_MAX 32
#define PROFILE_NAME_MAX 32
#define PROFILES_MAX 64

struct bmtrs80_profile {
	char id[PROFILE_ID_MAX + 1];      /* its folder in profiles/, or "main" */
	char name[PROFILE_NAME_MAX + 1];
};

/* What a profile sets up. */
#define PROFILE_DISKS_MAX 9        /* four drives, a cassette, four hard disks */
#define PROFILE_TAGS_MAX 6
struct bmtrs80_profile_summary {
	char machine[24];                 /* "Model III" */
	int tags;
	char tag[PROFILE_TAGS_MAX][24];   /* "48K", "Turbo" */
	int disks;
	struct {
		char drive[8];                /* ":0" */
		char image[128];              /* its name, without the folder */
	} disk[PROFILE_DISKS_MAX];
};

/* The settings, in place of host_option() and the others (host.h): the
   TRS-80's own (auto_dos, joystick, palette) are the running profile's, all
   the others the card's bmtrs80.cfg's. */
const char *bmtrs80_option(const char *name, const char *default_value);
int bmtrs80_option_int(const char *name, int default_value);
/* Changes a setting and saves it. FALSE if it can't be. */
int bmtrs80_option_save(const char *name, const char *value);
/* The running profile's bmtrs80.t8c, SDLTRS's settings. */
void bmtrs80_t8c_path(char *path, size_t size);

/* At boot, before any of the settings are used: the profile to start with. */
void bmtrs80_profiles_start(void);
/* Something to tell about it ("" if not): the one chosen couldn't be used. */
const char *bmtrs80_profiles_message(void);

const struct bmtrs80_profile *bmtrs80_profile_running(void);
/* Main, then the others by name. Returns how many. */
int bmtrs80_profiles_list(struct bmtrs80_profile list[PROFILES_MAX]);
void bmtrs80_profile_summary(const char *id, struct bmtrs80_profile_summary *s);

/* Each FALSE if it can't be done, with the reason in WHY. */

/* ID's TRS-80 is the one from the next reboot, which is the caller's to ask
   for (bmtrs80_request_power()). */
int bmtrs80_profile_switch(const char *id, char *why, size_t size);
/* A new profile with the settings as they are, which the TRS-80 goes on
   running as. */
int bmtrs80_profile_create(const char *name, char *why, size_t size);
int bmtrs80_profile_rename(const char *id, const char *name, char *why, size_t size);
int bmtrs80_profile_delete(const char *id, char *why, size_t size);
/* A profile for each model the card has a ROM for (the 4P needs none), named
   after it, with the other settings as they are; a model that has one is left
   alone. Returns how many were made, or -1. The one running stays. */
int bmtrs80_profiles_for_models(char *why, size_t size);

#endif /* BMTRS80_PROFILES_H_ */
