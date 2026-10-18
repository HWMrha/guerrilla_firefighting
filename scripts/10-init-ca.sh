#!/usr/bin/env bash
# P1-T1: Initialize the Root CA without overwriting existing material.
set -euo pipefail
umask 077

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT_DIR"

CFG="pki/ca/openssl.cnf"
CADIR="pki/ca"
KEY="$CADIR/private/ca.key.pem"
CERT="$CADIR/ca.crt.pem"

[[ -f "$CFG" ]] || {
    echo "ERROR: Missing CA configuration: $CFG" >&2
    exit 1
}

mkdir -p "$CADIR/private" "$CADIR/certs" \
         "$CADIR/newcerts" "$CADIR/crl"

if [[ -e "$CERT" && -e "$KEY" ]]; then
    echo "CA already exists. Leaving existing key and certificate unchanged."
    exit 0
fi

if [[ -e "$CERT" || -e "$KEY" ]]; then
    echo "ERROR: Incomplete CA state: key or certificate is missing." >&2
    echo "Refusing to create or replace CA material automatically." >&2
    exit 1
fi

touch "$CADIR/index.txt"
[[ -f "$CADIR/serial" ]] || printf '1000\n' > "$CADIR/serial"
[[ -f "$CADIR/crlnumber" ]] || printf '1000\n' > "$CADIR/crlnumber"

if [[ ! -f "$KEY" ]]; then
    openssl genrsa -aes256 -out "$KEY" 4096
    chmod 600 "$KEY"
fi

openssl req -new -x509 \
    -config "$CFG" \
    -key "$KEY" \
    -days 3650 \
    -sha256 \
    -extensions v3_ca \
    -out "$CERT"

chmod 644 "$CERT"

echo "== CA certificate =="
openssl x509 -in "$CERT" -noout -subject -issuer \
    -ext basicConstraints,keyUsage
