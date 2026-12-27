#!/usr/bin/env bash
# P1-T1  Create the self-signed root CA.
# Run from the project root:  ./scripts/10-init-ca.sh
set -euo pipefail
CFG=pki/openssl-ca.cnf
CADIR=pki/ca

mkdir -p "$CADIR/certs" "$CADIR/newcerts"
touch "$CADIR/index.txt"
[ -f "$CADIR/serial" ]   || echo 1000 > "$CADIR/serial"
[ -f "$CADIR/crlnumber" ] || echo 1000 > "$CADIR/crlnumber"

# 1+3) RSA-4096 CA key, passphrase-protected (never committed).
if [ ! -f "$CADIR/ca.key.pem" ]; then
  openssl genrsa -aes256 -out "$CADIR/ca.key.pem" 4096
  chmod 600 "$CADIR/ca.key.pem"
fi

# Self-signed CA certificate (public, safe to commit).
openssl req -x509 -new -config "$CFG" \
  -key "$CADIR/ca.key.pem" \
  -days 3650 -sha256 \
  -extensions v3_ca \
  -out "$CADIR/ca.crt.pem"

echo "== CA certificate =="
openssl x509 -in "$CADIR/ca.crt.pem" -noout -subject -issuer \
  -ext basicConstraints,keyUsage
