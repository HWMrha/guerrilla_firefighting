#!/bin/sh
# P6-T2: defenseless baseline build za AArch64 target.
# VAZNO: SDK (environment-setup) ukljucuje security_flags.inc po defaultu
# (-fstack-protector-strong, -D_FORTIFY_SOURCE=2, -mbranch-protection=standard,
#  -Werror=format-security). Ovde ih sve eksplicitno gasimo da dobijemo
# nulti nivo odbrane za Fazu 6. Phase 7 ce ih vratiti image-wide.
set -e
: "${CC:?source-uj SDK environment-setup pre pokretanja}"

NOHARDEN="-O0 -g \
-fno-stack-protector \
-U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 \
-mbranch-protection=none \
-no-pie -fno-pie \
-Wno-error=format-security -Wno-format-security"

mkdir -p vuln/build
$CC $NOHARDEN -z execstack -o vuln/build/overflow vuln/overflow.c   # execstack: NX off
$CC $NOHARDEN              -o vuln/build/fmt      vuln/fmt.c
echo ">> napravljeno: build/overflow build/fmt"
