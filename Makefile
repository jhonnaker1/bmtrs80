#
# Makefile for the BMTRS80 kernel image.
#
# Run ./make_all.sh once first; it builds circle-stdlib and then this.
# After that "make" rebuilds the kernel image for the board circle-stdlib is
# built for: kernel7.img (Pi 2), kernel8-32.img (Pi 3), kernel8-rpi4.img
# (Pi 4, 64-bit) or kernel_2712.img (Pi 5, 64-bit).
# ./build_sdcard.sh stages everything for the SD card in build/sdcard.
#

ROOT := $(CURDIR)

ifeq ($(wildcard third_party/circle-stdlib/Config.mk),)
$(error circle-stdlib is not configured. Run ./make_all.sh first)
endif

include third_party/circle-stdlib/Config.mk
# RASPPI (the board) is in Circle's own Config.mk, which circle-stdlib's
# configure writes and Circle's Rules.mk reads; it's needed here first to
# pick the board's display and sound code.
include $(CIRCLEHOME)/Config.mk

BMTRS80_VERSION ?= $(shell tools/version.sh --semver)
BMTRS80_GIT ?= $(shell tools/version.sh --git)
SDLTRS := third_party/sdltrs/src
# The SDLTRS commit third_party/sdltrs is a copy of.
SDLTRS_VERSION := $(shell cut -c1-7 third_party/sdltrs/COMMIT)

include src/port/sdltrs.mk
# zlib: screen captures and release zips.
include src/port/zlib.mk

BUILD := build
SDLTRS_OBJS := $(addprefix $(BUILD)/sdltrs/,$(SDLTRS_SRCS:.c=.o))
SDLTRS_LIB := $(BUILD)/libsdltrs.a
ZLIB := third_party/zlib
ZLIB_OBJS := $(addprefix $(BUILD)/zlib/,$(ZLIB_SRCS:.c=.o))
ZLIB_LIB := $(BUILD)/libz.a

OBJS = src/main.o src/kernel.o src/logging.o src/options.o \
       src/port/platform.o src/port/menu.o src/port/osd.o \
       src/port/fswrap.o src/port/usbsticks.o src/port/posix_extra.o \
       src/port/screen_capture.o src/port/webjob.o src/port/media.o \
       src/port/profiles.o src/port/videomode.o \
       $(addprefix src/port/,$(SDLTRS_PORT_SRCS:.c=.o)) \
       src/network.o src/network_time_sync.o \
       src/webui/webui.o src/webui/webui_http.o src/webui/webui_fs.o \
       src/webui/webui_machine.o src/webui/webui_jobs.o \
       src/webui/webui_assets.o \
       src/sdcard/sd_fs_fatfs.o src/sdcard/sd_fs_file.o

# The updater (src/update/) is built in when updater.cfg says updater = on
# or kernel_only; otherwise a stub whose two entry points do nothing (see
# docs/BUILDING.md).
UPDATER_KERNEL := $(shell python3 tools/update/updater_cfg.py kernel 2>/dev/null)
ifeq ($(UPDATER_KERNEL),yes)
OBJS += src/update/update_boot.o src/update/update_view.o src/update/update_host.o \
        src/update/update_apply.o src/update/update_plan.o src/update/update_manifest.o \
        src/update/update_zip.o src/update/update_hash.o
else
OBJS += src/update/update_stub.o
endif

# Display and sound. The Pi 2 and 3 use the VideoCore through VCHIQ
# (dispmanx, from BMC64); the Pi 4 and 5 use Circle's framebuffer and HDMI
# sound drivers (src/av/, shared by both; see docs/PI4.md and docs/PI5.md).
ifneq ($(filter 4 5,$(RASPPI)),)
OBJS += src/av/video.o src/av/sound.o src/av/hdmisound.o src/av/scaler.o \
        src/kms/common/filter.o src/kms/common/modes.o \
        src/v3d/gpu.o src/v3d/draw.o src/v3d/crt.o \
        src/v3d/shaders.o
# The direct display driver: the Pi 4's (src/kms/pi4/) or the Pi 5's
# (src/kms/pi5/), with shared filter kernels and mode calculations.
ifeq ($(RASPPI),4)
OBJS += src/kms/pi4/dlist.o src/kms/pi4/hvs.o src/kms/pi4/display.o \
        src/kms/pi4/phy.o src/kms/pi4/modeset.o
else
OBJS += src/kms/pi5/dlist.o src/kms/pi5/hvs.o src/kms/pi5/display.o \
        src/kms/pi5/phy.o src/kms/pi5/modeset.o \
        src/pi45/board.o src/pi45/fan.o
endif
# Smooth scaling and the CRT shader are drawn by the ARM: -O3 lets GCC turn
# their per-pixel loops into NEON code (tools/pi4scaler tests the same).
src/av/scaler.o: OPTIMIZE = -O3
else
OBJS += src/fbl.o src/crt_pi_idx.o src/crt_pi_rgb.o src/vchiqsound.o \
        src/vchiqsoundbasedevice.o
endif

include $(CIRCLEHOME)/Rules.mk

INCLUDE := $(CIRCLE_STDLIB_INCLUDES) $(INCLUDE) -I $(CIRCLEHOME)/addon/fatfs

# See src/port/fswrap.c; exit() is SDLTRS's Quit (platform.c).
LDFLAGS += --wrap=stat --wrap=lstat --wrap=open --wrap=fopen --wrap=opendir \
           --wrap=readdir --wrap=closedir --wrap=unlink --wrap=rename --wrap=mkdir \
           --wrap=exit

VERSION_DEFINES = -DBMTRS80_VERSION=\"$(BMTRS80_VERSION)\" \
                  -DBMTRS80_GIT=\"$(BMTRS80_GIT)\" -DSDLTRS_GIT=\"$(SDLTRS_VERSION)\"
CFLAGS += $(VERSION_DEFINES)
CPPFLAGS += $(VERSION_DEFINES)

src/port/%.o src/port/%.d: CFLAGS += -std=gnu11

# SDLTRS: compiled into build/ so its source folder stays clean, with its
# own options (sdltrs.mk). A static pattern rule: Circle's own %.o: %.c
# (Rules.mk) would otherwise be tried first (make 3.81, macOS's, takes
# the first rule that matches).
$(SDLTRS_OBJS): $(BUILD)/sdltrs/%.o: $(SDLTRS)/%.c src/port/compat/SDL.h
	@mkdir -p $(dir $@)
	@echo "  CC    $<"
	@$(CC) $(CFLAGS) $(SDLTRS_CFLAGS) -c -o $@ $<

$(SDLTRS_LIB): $(SDLTRS_OBJS)
	@echo "  AR    $@"
	@rm -f $@
	@$(AR) cr $@ $(SDLTRS_OBJS)

# zlib, likewise.
$(ZLIB_OBJS): $(BUILD)/zlib/%.o: $(ZLIB)/%.c
	@mkdir -p $(dir $@)
	@echo "  CC    $<"
	@$(CC) $(CFLAGS) $(ZLIB_CFLAGS) -c -o $@ $<

$(ZLIB_LIB): $(ZLIB_OBJS)
	@echo "  AR    $@"
	@rm -f $@
	@$(AR) cr $@ $(ZLIB_OBJS)

# The port's files see SDLTRS's headers and compat/SDL.h.
src/port/%.o src/port/%.d: CFLAGS += -I src/port/compat -I $(SDLTRS) -I $(ZLIB)
src/update/%.o src/update/%.d: CFLAGS += -std=gnu11 -I $(ZLIB)

# The web UI's pages are compiled in. Regenerate them when they change, or
# when the Update page's settings (updater.cfg) or its list of official
# releases (release/release_digests.txt) do.
WEBUI_ASSETS = $(shell find src/webui/assets -type f)
src/webui/webui_assets.c: $(WEBUI_ASSETS) tools/gen_webui_assets.py \
                          release/release_digests.txt $(wildcard updater.cfg)
	@echo "  GEN   $@"
	@python3 tools/gen_webui_assets.py

$(TARGET).img: $(SDLTRS_LIB) $(ZLIB_LIB)

ifneq ($(filter 4 5,$(RASPPI)),)
VIDEOCORE_LIBS :=
else
VIDEOCORE_LIBS := \
	$(CIRCLEHOME)/addon/vc4/vchiq/libvchiq.a \
	$(CIRCLEHOME)/addon/vc4/interface/bcm_host/libbcm_host.a \
	$(CIRCLEHOME)/addon/vc4/interface/khronos/libkhrn_client.a \
	$(CIRCLEHOME)/addon/vc4/interface/vmcs_host/libvmcs_host.a \
	$(CIRCLEHOME)/addon/vc4/interface/vcos/libvcos.a \
	$(CIRCLEHOME)/addon/linux/liblinuxemu.a
endif

LIBS := $(SDLTRS_LIB) $(ZLIB_LIB) \
	$(CIRCLE_STDLIB_INSTALL_DIR)/lib/libm.a \
	$(CIRCLE_STDLIB_INSTALL_DIR)/lib/libc.a \
	$(CIRCLE_STDLIB_INSTALL_DIR)/lib/libcirclenewlib.a \
	$(CIRCLEHOME)/addon/SDCard/libsdcard.a \
	$(CIRCLEHOME)/lib/usb/libusb.a \
	$(CIRCLEHOME)/lib/input/libinput.a \
	$(CIRCLEHOME)/addon/fatfs/libfatfs.a \
	$(CIRCLEHOME)/lib/fs/libfs.a \
	$(CIRCLEHOME)/lib/net/libnet.a \
	$(CIRCLEHOME)/addon/wlan/hostap/wpa_supplicant/libwpa_supplicant.a \
	$(CIRCLEHOME)/addon/wlan/libwlan.a \
	$(VIDEOCORE_LIBS) \
	$(CIRCLEHOME)/lib/sound/libsound.a \
	$(CIRCLEHOME)/lib/sched/libsched.a \
	$(CIRCLEHOME)/lib/libcircle.a

EXTRACLEAN += $(OBJS) src/*.o src/port/*.d src/*.d src/webui/*.d src/sdcard/*.d \
              src/av/*.o src/av/*.d src/kms/common/*.o src/kms/common/*.d \
              src/kms/pi4/*.o src/kms/pi4/*.d \
              src/kms/pi5/*.o src/kms/pi5/*.d src/v3d/*.o src/v3d/*.d \
              src/pi45/*.o src/pi45/*.d src/update/*.o src/update/*.d
.PHONY: distclean

distclean: clean
	rm -rf $(BUILD)

-include $(DEPS)
