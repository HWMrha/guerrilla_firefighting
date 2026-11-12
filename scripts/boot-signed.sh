#!/usr/bin/env bash
# Boot the Phase 4 signed FIT. Extra arguments are passed to QEMU.
set -euo pipefail
D=${D:-build/tmp/deploy/images/qemuarm64-secureboot}
P=${P:-build/phase4/p4}
exec bash "$(dirname "$0")/run.sh" "$D" -no-reboot -dtb "$P/control.dtb" \
  -device loader,file="$P/out/fit-signed.itb",addr=0x50000000,force-raw=on "$@"
