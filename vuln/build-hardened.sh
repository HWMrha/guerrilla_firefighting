#!/bin/sh
set -e
: "${CC:?source-uj SDK environment-setup}"
HARDEN="-O2 -fstack-protector-strong -D_FORTIFY_SOURCE=2 \
-fstack-clash-protection -mbranch-protection=standard \
-fPIE -pie -Wl,-z,relro,-z,now -Wl,-z,noexecstack"
mkdir -p vuln/build
$CC $HARDEN -o vuln/build/overflow_hard vuln/overflow.c
# fmt: -Werror=format-security bi SPRECIO kompajl (to je T4 poenta #1);
# spustamo na warning da bismo testirali RUNTIME FORTIFY (%n) u T4.
$CC $HARDEN -Wno-error=format-security -o vuln/build/fmt_hard vuln/fmt.c
echo ">> hardened spreman"
