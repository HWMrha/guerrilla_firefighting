#!/usr/bin/env bash
# P1-T2: Sign a target CSR on the host.
# The target private key must remain on the target.
set -euo pipefail
umask 077

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT_DIR"

CFG="pki/ca/openssl.cnf"
CA_CERT="pki/ca/ca.crt.pem"
CSR="${1:-pki/requests/target.csr.pem}"
OUT="${2:-pki/certs/target.crt.pem}"

for file in "$CFG" "$CA_CERT" "$CSR" \
            "pki/ca/private/ca.key.pem" \
            "pki/ca/index.txt" "pki/ca/serial"; do
    if [[ ! -f "$file" ]]; then
        echo "ERROR: Required file not found: $file" >&2
        exit 1
    fi
done

if [[ -e "$OUT" ]]; then
    echo "ERROR: Output certificate already exists: $OUT" >&2
    echo "Refusing to overwrite it. Choose another output path if needed." >&2
    exit 1
fi

mkdir -p "$(dirname -- "$OUT")"

echo "== CSR contents =="
openssl req -in "$CSR" -noout -subject -verify

echo "== Signing CSR =="
openssl ca -batch \
    -config "$CFG" \
    -extensions v3_cert \
    -days 375 \
    -notext \
    -md sha256 \
    -in "$CSR" \
    -out "$OUT"

echo "== Issued certificate =="
openssl x509 -in "$OUT" -noout -subject -issuer

echo "== Verify against CA =="
openssl verify -CAfile "$CA_CERT" "$OUT"

echo "Certificate created at: $OUT"
echo "Transfer only the public certificate to the target."
