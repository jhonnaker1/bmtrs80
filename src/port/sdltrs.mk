#
# sdltrs.mk - the SDLTRS sources BMTRS80 builds.
#
# These come unmodified from the copy in third_party/sdltrs (SDLTRS, the
# SDL port of Tim Mann's xtrs, by Mark Grebe and Jens Guenther). The list
# is SDLTRS's own src/Makefile's, without main.c (BMTRS80's platform.c
# starts it instead), the Z80 debugger (debug.c, dis.c: it reads a
# terminal) and the X11 clipboard (PasteManager.c). SDLTRS is built as its
# SDL 1.2 version without X (-DNOX), with sound (-DAUDIO), against
# src/port/compat/SDL.h, which src/port/sdl_shim.c implements.
#
# When updating SDLTRS, check src/Makefile for added or removed files (see
# docs/UPDATING.md).
#

SDLTRS_SRCS = \
	error.c \
	trs_cassette.c \
	trs_clones.c \
	trs_cmd_rom.c \
	trs_cp500.c \
	trs_disk.c \
	trs_hard.c \
	trs_imp_exp.c \
	trs_interrupt.c \
	trs_io.c \
	trs_memory.c \
	trs_mkdisk.c \
	trs_options.c \
	trs_printer.c \
	trs_sdl_gui.c \
	trs_sdl_interface.c \
	trs_sdl_keyboard.c \
	trs_state_save.c \
	trs_stringy.c \
	trs_uart.c \
	z80.c

# BMTRS80's front end.
SDLTRS_PORT_SRCS = \
	audio.c \
	input.c \
	roms.c \
	screen.c \
	sdl_shim.c

# SDLTRS's own warnings are left alone (-w): the sources are kept as they
# are. The paths are from the root of the repository, or SDLTRS_ROOT.
SDLTRS_ROOT ?= .
SDLTRS_CFLAGS = -std=gnu11 -DNOX -DAUDIO -w -I $(SDLTRS_ROOT)/src/port/compat \
                -I $(SDLTRS_ROOT)/third_party/sdltrs/src
