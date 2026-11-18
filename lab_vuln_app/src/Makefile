# Four binaries that together prove the whole lesson:
#   parsrv_vuln_insecure    bad code + NO flags   -> every exploit works
#   parsrv_vuln_hardened    bad code + ALL flags  -> flags catch the bugs
#   parsrv_secure_insecure  good code + NO flags  -> safe anyway (good practices)
#   parsrv_secure_hardened  good code + ALL flags -> belt and suspenders
CC ?= gcc
BASE_SECURE = -g -O2 -Wall -Wextra
BASE_INSECURE = -g -O0 -Wall -Wextra -fno-inline

# "no mitigations" baseline (Phase 6)
NOFLAGS = -fno-stack-protector -no-pie -z execstack -z norelro -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0

# full toolchain hardening (Phase 7). On AArch64 add: -mbranch-protection=standard
HARD = -fstack-protector-strong -D_FORTIFY_SOURCE=2 -D_GLIBCXX_ASSERTIONS \
       -fPIE -pie -Wl,-z,relro,-z,now -Wl,-z,noexecstack -fstack-clash-protection

all: parsrv_vuln_insecure parsrv_vuln_hardened parsrv_secure_insecure parsrv_secure_hardened

parsrv_vuln_insecure:   parsrv_vuln.c   ; $(CC) $(BASE_INSECURE) $(NOFLAGS) $< -o $@
parsrv_vuln_hardened:   parsrv_vuln.c   ; $(CC) $(BASE_SECURE) $(HARD)    $< -o $@
parsrv_secure_insecure: parsrv_secure.c ; $(CC) $(BASE_INSECURE) $(NOFLAGS) $< -o $@
parsrv_secure_hardened: parsrv_secure.c ; $(CC) $(BASE_SECURE) $(HARD)    $< -o $@

clean: ; rm -f parsrv_vuln_insecure parsrv_vuln_hardened parsrv_secure_insecure parsrv_secure_hardened
.PHONY: all clean
