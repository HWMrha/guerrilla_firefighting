#!/usr/bin/env bash
# P11: full chain TF-A -> U-Boot (A/B env) -> signed FIT from the active slot.
# -smp/-m must match phase4/virt.dtb; the public FIT key comes in via -dtb (Phase 4).
# Every guest reset starts a fresh QEMU (-no-reboot + loop), i.e. a power cycle:
# the 4th boot inside one QEMU process hangs at "Starting kernel" (cause unknown).
set -euo pipefail
DEPLOY=${DEPLOY:-build/tmp/deploy/images/qemuarm64-secureboot}
DISK=${DISK:-build/ab-disk.qcow2}
CONTROL_DTB=${CONTROL_DTB:-build/phase4/p4/control.dtb}
while true; do
  qemu-system-aarch64 \
    -machine virt,secure=on,acpi=off -cpu cortex-a57 -smp 4 -m 1024 \
    -bios "$DEPLOY/flash.bin" -dtb "$CONTROL_DTB" \
    -drive if=none,file="$DISK",id=hd0,format=qcow2 -device virtio-blk-device,drive=hd0 \
    -netdev user,id=net0,hostfwd=tcp::2222-:22 -device virtio-net-device,netdev=net0 \
    -nographic -no-reboot "$@"
  echo "--- reset: novi QEMU za 3 s (q = kraj) ---"
  key=""
  read -rsn1 -t 3 key || true
  if [ "$key" = q ]; then break; fi
done
