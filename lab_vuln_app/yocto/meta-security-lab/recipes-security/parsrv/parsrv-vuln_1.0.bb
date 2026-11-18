require parsrv.inc
SRC_URI += "file://parsrv_vuln.c"
SRCFILE = "parsrv_vuln.c"
BIN = "parsrv-vuln"

# --- Make it the Phase-6 "no mitigations" baseline, scoped to this package ---
# 1) Drop the distro security flags for this recipe (per-package override):
SECURITY_CFLAGS = ""
SECURITY_LDFLAGS = ""
# 2) Compile at -O0 so FORTIFY can't engage and frames stay predictable:
SELECTED_OPTIMIZATION = "-O0 -g -fno-inline"
DEBUG_OPTIMIZATION    = "-O0 -g -fno-inline"
# 3) Actively cancel the toolchain defaults (Yocto GCC is default-PIE+SSP):
CFLAGS:append  = " -fno-stack-protector -no-pie -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0"
LDFLAGS:append = " -no-pie -Wl,-z,execstack,-z,norelro"

# This binary is intentionally insecure; silence the QA checks that would
# (correctly) fail the build for an executable stack / missing PIE / RELRO.
INSANE_SKIP:${PN} += "execstack"
# Keep it out of production images by convention:
SUMMARY += " (INTENTIONALLY VULNERABLE — lab only)"
