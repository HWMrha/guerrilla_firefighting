#!/usr/bin/env bash
# P4-T3: derive the negative test images from out/fit-signed.itb.
#
#   fit-unsigned.itb  same kernel + DTB, packed as a FIT with hashes but no signature
#   fit-tampered.itb  fit-signed.itb with one bit flipped inside the kernel data
#
# With CONTROL_DTB set, each image is pre-checked on the host the same way
# U-Boot will check it: signed must pass, the other two must fail.
set -euo pipefail

OUT=${OUT:-$PWD/out}
MKIMAGE=${MKIMAGE:-mkimage}
FIT_CHECK_SIGN=${FIT_CHECK_SIGN:-fit_check_sign}
LOAD=0x40400000
FLIP_AT=0x10000   # offset into the kernel Image, well inside .text

[[ -n ${CONTROL_DTB:-} ]] && CONTROL_DTB=$(realpath "$CONTROL_DTB")
cd "$OUT"
[[ -f fit-signed.itb && -f Image && -f virt.dtb ]] || { echo "run build-fit.sh first" >&2; exit 1; }

# 1) Unsigned: what someone without the private key would produce.
"$MKIMAGE" -f auto -A arm64 -O linux -T kernel -C none -a $LOAD -e $LOAD \
	-d Image -b virt.dtb fit-unsigned.itb >/dev/null

# 2) Tampered: find the kernel inside the FIT via the arm64 Image header magic
#    "ARM\x64" at offset 0x38, then flip one bit FLIP_AT bytes into the Image.
magic=$(LC_ALL=C grep -obUaP '\x41\x52\x4d\x64' fit-signed.itb | head -n1 | cut -d: -f1)
[[ -n $magic ]] || { echo "arm64 Image magic not found" >&2; exit 1; }
pos=$(( magic - 0x38 + FLIP_AT ))
cp fit-signed.itb fit-tampered.itb
old=$(xxd -s "$pos" -l 1 -p fit-tampered.itb)
new=$(printf '%02x' $(( 0x$old ^ 0x01 )))
printf '%b' "\\x$new" | dd of=fit-tampered.itb bs=1 seek="$pos" conv=notrunc status=none
echo "tampered: byte at file offset $pos ($(printf '0x%x' "$pos")) 0x$old -> 0x$new"
ndiff=$( { cmp -l fit-signed.itb fit-tampered.itb || true; } | wc -l)
[[ $ndiff -eq 1 ]] || { echo "expected exactly one differing byte, got $ndiff" >&2; exit 1; }

# 3) Host-side pre-check (same verification code as U-Boot).
if [[ -n ${CONTROL_DTB:-} ]] && command -v "$FIT_CHECK_SIGN" >/dev/null; then
	for f in signed unsigned tampered; do
		if "$FIT_CHECK_SIGN" -f "fit-$f.itb" -k "$CONTROL_DTB" >"check-$f.log" 2>&1; then
			r=PASS; else r=FAIL; fi
		echo "fit-$f.itb: $r"
	done
fi
