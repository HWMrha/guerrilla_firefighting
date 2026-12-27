#!/bin/sh
# Mini checksec za AArch64 ELF. Canary/FORTIFY se citaju iz .dynsym
# (radi i za stripovane binarne fajlove).
b="$1"; READELF="${READELF:-readelf}"
echo "== $b =="
$READELF -h "$b" | grep -q 'Type:.*DYN'                 && echo "  PIE:     yes" || echo "  PIE:     NO"
$READELF -lW "$b" | grep -q 'GNU_STACK.*RWE'             && echo "  NX:      NO" || echo "  NX:      yes"
$READELF -W --dyn-syms "$b" 2>/dev/null | grep -qi __stack_chk && echo "  Canary:  yes" || echo "  Canary:  NO"
$READELF -W --dyn-syms "$b" 2>/dev/null | grep -qiE '__[a-z_]+_chk' && echo "  FORTIFY: yes" || echo "  FORTIFY: NO"
if $READELF -lW "$b" | grep -q GNU_RELRO; then
  $READELF -dW "$b" | grep -qi 'BIND_NOW\|FLAGS.*NOW' && echo "  RELRO:   full" || echo "  RELRO:   partial"
else echo "  RELRO:   none"; fi
$READELF -nW "$b" 2>/dev/null | grep -qiE 'BTI|PAC|AArch64 feature' && echo "  BTI/PAC: yes" || echo "  BTI/PAC: no"
