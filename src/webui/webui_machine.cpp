//
// webui_machine.cpp
//
// BMC64 - A bare metal Commodore emulator for Raspberry Pi
// Copyright (C) 2026 aminch <https://github.com/aminch>
//
// This program is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, either version 3 of the License, or
// (at your option) any later version.
//
// This program is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with this program.  If not, see <https://www.gnu.org/licenses/>.
//
// Modified for BMA800XL from BMC64's src/webui/webui_machine.cpp: the
// Atari 800XL's name, settings file and the file types atari800 can start,
// in place of BMC64's machines.
//
// Modified for BMApple2, BMAtariST, BMTI994A and BMTRS80.
//

#include "webui.h"

#if BMC64_WEBUI

#include "webui_machine.h"

#include <stdio.h>

// The machine running (src/port/platform.c).
extern "C" const char *bmtrs80_machine_text(void);
// What goes in its drives (src/port/media.c).
extern "C" const char *const bmtrs80_floppy_exts[];
extern "C" const char *const bmtrs80_cassette_exts[];

namespace {

// What the TRS-80 can start (emu_autostart_interrupt() in
// src/port/platform.c): disk images, which go in drive :0 and start it
// afresh, programs (.cmd), which are run, cassettes, and saved states.
const char *const kRunTypes[] = {
    "dsk", "dmk", "jv1", "jv3", "cmd", "cas", "cpt", "wav", "t8s", 0,
};

const WebUiMachine kMachine = {
    "/bmtrs80.cfg", kRunTypes,
};

char Lower(char c) {
  return (c >= 'A' && c <= 'Z') ? (char) (c - 'A' + 'a') : c;
}

}  // namespace

const WebUiMachine *WebUiMachineGet(void) {
  return &kMachine;
}

const char *WebUiMachineName(void) {
  return bmtrs80_machine_text();
}

boolean WebUiMachineCanRun(const char *ext) {
  for (const char *const *type = kMachine.run_types; *type != 0; type++) {
    const char *a = ext;
    const char *b = *type;
    while (*a != '\0' && Lower(*a) == *b) {
      a++;
      b++;
    }
    if (*a == '\0' && *b == '\0') return TRUE;
  }
  return FALSE;
}

// The names of TYPES as a JSON list's contents.
static boolean TypesJson(const char *const *types, char *out, unsigned size) {
  unsigned used = 0;
  out[0] = '\0';
  for (; *types != 0; types++) {
    int n = snprintf(out + used, size - used, "%s\"%s\"",
                     used == 0 ? "" : ",", *types);
    if (n < 0 || (unsigned) n >= size - used) return FALSE;
    used += (unsigned) n;
  }
  return TRUE;
}

int WebUiMachineCapsJson(char *out, unsigned size) {
  char run[128], floppy[64], cas[64];
  if (!TypesJson(kMachine.run_types, run, sizeof(run)) ||
      !TypesJson(bmtrs80_floppy_exts, floppy, sizeof(floppy)) ||
      !TypesJson(bmtrs80_cassette_exts, cas, sizeof(cas))) {
    return -1;
  }

  int length = snprintf(out, size,
                        "{\"settings\":\"%s\",\"run\":[%s],"
                        "\"disk\":{\"floppy\":[%s],\"cas\":[%s]}}",
                        kMachine.settings, run, floppy, cas);
  if (length < 0 || (unsigned) length >= size) return -1;
  return length;
}

#endif  // BMC64_WEBUI
