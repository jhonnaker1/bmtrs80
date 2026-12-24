/*
 * webjob.h - what the web UI asks of the emulator, with an answer
 * (webjob.c).
 *
 * This file is part of BMTRS80, a bare metal TRS-80 emulator for the
 * Raspberry Pi. See LICENSE for licensing details.
 */

#ifndef BMTRS80_WEBJOB_H_
#define BMTRS80_WEBJOB_H_

#ifdef __cplusplus
extern "C" {
#endif

enum bmtrs80_job {
	/* Answered with JSON; also while a menu is open. */
	JOB_MEDIA_LIST,
	JOB_PROFILE_LIST,
	/* The drive ("d0" to "d3", "cas") and, to insert, the image's path. */
	JOB_INSERT,
	JOB_EJECT,
	/* The profile's id (its name, to make one), and the new name. */
	JOB_PROFILE_SWITCH,
	JOB_PROFILE_CREATE,
	JOB_PROFILE_RENAME,
	JOB_PROFILE_DELETE,
	/* One for each model that has none. */
	JOB_PROFILE_MODELS
};

/* For the web UI, on its core. Asks for JOB: FALSE if an earlier one isn't
   finished. */
int bmtrs80_job_request(enum bmtrs80_job job, const char *a, const char *b);
/* 0 until it is done, then the HTTP status, with the answer in *TEXT until
   bmtrs80_job_release(). GIVE_UP: 504 if it isn't done (nothing to release). */
int bmtrs80_job_result(const char **text, int give_up);
/* After an answer of 202 the Pi reboots: release it once that is sent. */
void bmtrs80_job_release(void);

/* For the emulator. Does the job waiting, if it is one for now. */
enum bmtrs80_job_when {
	JOBS_RUNNING,    /* as SDLTRS looks for events */
	JOBS_MENU,       /* a menu is open: only the lists */
	JOBS_UPDATING    /* the updater's screen: the lists; the rest is refused */
};
void bmtrs80_do_jobs(enum bmtrs80_job_when when);
/* One is waiting that the menu has to close for. */
int bmtrs80_job_pending(void);

#ifdef __cplusplus
}
#endif

#endif
