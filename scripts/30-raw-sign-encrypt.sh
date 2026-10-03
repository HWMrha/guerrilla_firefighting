#!/usr/bin/env bash
# P1-T3  Low-level primitives with the issued keys.
# Demonstrates: (a) detached signature + verify, (b) public-key encrypt/decrypt.
# In the real lab the key halves live on different machines; here we show the
# exact commands each side runs.
set -euo pipefail
KEY=${TARGET_KEY:-pki/ca/target.key.pem}   # private half (on the target)
CRT=${TARGET_CRT:-pki/target.crt.pem}      # cert carrying the public half
MSG=${1:-message.txt}
[ -f "$MSG" ] || echo "hello from the security lab" > "$MSG"

# extract the public key from the certificate (host side)
openssl x509 -in "$CRT" -pubkey -noout > pki/target.pub.pem

# (a) SIGN on the holder of the private key, VERIFY with the public key
openssl dgst -sha256 -sign "$KEY" -out "$MSG.sig" "$MSG"
openssl dgst -sha256 -verify pki/target.pub.pem -signature "$MSG.sig" "$MSG" \
  && echo "signature: OK"

# (b) ENCRYPT to the public key, DECRYPT with the private key
openssl pkeyutl -encrypt -pubin -inkey pki/target.pub.pem \
  -in "$MSG" -out "$MSG.enc"
openssl pkeyutl -decrypt -inkey "$KEY" -in "$MSG.enc" -out "$MSG.dec"
cmp -s "$MSG" "$MSG.dec" && echo "decrypt: matches original"
