# #!/usr/bin/env bash
# # Manual boot of the qemuarm64-secureboot image — the "by hand" equivalent of
# # `runqemu qemuarm64-secureboot slirp nographic`. Pass the deploy images dir.
# #
# #   ./scripts/run.sh build/tmp/deploy/images/qemuarm64-secureboot
# #
# # SSH into the guest afterwards (slirp forwards guest:22 -> host:2222):
# #   ssh -p 2222 root@localhost
# set -euo pipefail
# DEPLOY="${1:?usage: run.sh <.../deploy/images/qemuarm64-secureboot>}"
# ROOTFS="${DEPLOY}/core-image-base-qemuarm64-secureboot.rootfs.wic.qcow2"

# exec qemu-system-aarch64 \
#   -machine virt,secure=on,acpi=off \
#   -cpu cortex-a57 \
#   -smp 4 -m 1024 \
#   -bios "${DEPLOY}/flash.bin" \
#   -drive if=none,file="${ROOTFS}",id=hd0,format=qcow2 \
#   -device virtio-blk-device,drive=hd0 \
#   -netdev user,id=net0,hostfwd=tcp::2222-:22 \
#   -device virtio-net-device,netdev=net0 \
#   -nographic

#!/usr/bin/env bash
set -euo pipefail

DEPLOY="${1:?usage: run.sh <.../deploy/images/qemuarm64-secureboot>}"

ROOTFS="${DEPLOY}/core-image-base-qemuarm64-secureboot.rootfs.wic.qcow2"
KERNEL="${DEPLOY}/Image"
BIOS="${DEPLOY}/flash.bin"

exec qemu-system-aarch64 \
  -machine virt,secure=on \
  -cpu cortex-a57 \
  -smp 4 -m 1024 \
  -bios "${BIOS}" \
  -kernel "${KERNEL}" \
  -append "root=/dev/vda2 rw mem=1024M ip=dhcp console=ttyAMA0 console=hvc0 swiotlb=0" \
  -drive if=none,file="${ROOTFS}",id=hd0,format=qcow2 \
  -device virtio-blk-device,drive=hd0 \
  -netdev user,id=net0,hostfwd=tcp::2222-:22 \
  -device virtio-net-device,netdev=net0 \
  -nographic