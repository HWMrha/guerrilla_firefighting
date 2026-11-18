require parsrv.inc
SRC_URI += "file://parsrv_secure.c"
SRCFILE = "parsrv_secure.c"
BIN = "parsrv-secure"
# Nothing special: this recipe deliberately keeps ALL default Yocto hardening.
