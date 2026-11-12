#!/usr/bin/env bash
# P4-T2: build a FIT whose configuration node is signed.
#
#   IMAGE        arm64 kernel Image (tmp/deploy/images/<machine>/Image)
#   VIRT_DTB     DTB dumped from QEMU with the same -machine/-cpu/-m/-smp as run.sh
#   KEYDIR       directory with <KEYNAME>.key and <KEYNAME>.crt (outside the repo)
#   KEYNAME      must match key-name-hint in the .its (default: dev)
#   CONTROL_DTB  optional: U-Boot control DTB with the public key, for a host-side check
#   OUT          output directory (default: ./out)
set -euo pipefail

: "${IMAGE:?set IMAGE}"
: "${VIRT_DTB:?set VIRT_DTB}"
: "${KEYDIR:?set KEYDIR}"
KEYNAME=${KEYNAME:-dev}
OUT=${OUT:-$PWD/out}
MKIMAGE=${MKIMAGE:-mkimage}
FIT_CHECK_SIGN=${FIT_CHECK_SIGN:-fit_check_sign}
HERE=$(cd "$(dirname "$0")" && pwd)

[[ -f $KEYDIR/$KEYNAME.key && -f $KEYDIR/$KEYNAME.crt ]] \
	|| { echo "missing $KEYDIR/$KEYNAME.{key,crt}" >&2; exit 1; }
grep -q "key-name-hint = \"$KEYNAME\"" "$HERE/qemu-virt.its" \
	|| { echo "KEYNAME=$KEYNAME does not match key-name-hint in qemu-virt.its" >&2; exit 1; }

# dtc resolves /incbin/ relative to the .its, so stage everything side by side.
mkdir -p "$OUT"
cp "$IMAGE" "$OUT/Image"
cp "$VIRT_DTB" "$OUT/virt.dtb"
cp "$HERE/qemu-virt.its" "$OUT/qemu-virt.its"

"$MKIMAGE" -f "$OUT/qemu-virt.its" -k "$KEYDIR" "$OUT/fit-signed.itb"

# Acceptance: a signature value exists on the configuration node.
fdtget -t bx "$OUT/fit-signed.itb" /configurations/conf-1/signature-1 value >/dev/null \
	|| { echo "no signature on /configurations/conf-1" >&2; exit 1; }
echo "signed nodes: $(fdtget "$OUT/fit-signed.itb" /configurations/conf-1/signature-1 hashed-nodes)"

if [[ -n ${CONTROL_DTB:-} ]] && command -v "$FIT_CHECK_SIGN" >/dev/null; then
	"$FIT_CHECK_SIGN" -f "$OUT/fit-signed.itb" -k "$CONTROL_DTB"
fi

echo "OK: $OUT/fit-signed.itb"
