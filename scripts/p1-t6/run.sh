#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT_DIR"

SECONDS_PER_TEST="${SECONDS_PER_TEST:-3}"
OUT_DIR="scripts/p1-t6/evidence"
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

command -v openssl >/dev/null

mkdir -p "$OUT_DIR"
RESULT="$OUT_DIR/benchmark.txt"

{
    echo "P1-T6: Symmetric vs Asymmetric Cryptography"
    echo "Date: $(date -Is)"
    echo
    echo "=== Environment ==="
    openssl version
    echo
    echo "=== AES-256-CBC benchmark ==="
    echo "Duration per test: ${SECONDS_PER_TEST}s"
    openssl speed -seconds "$SECONDS_PER_TEST" -evp aes-256-cbc
    echo
    echo "=== RSA-2048 benchmark ==="
    echo "Duration per test: ${SECONDS_PER_TEST}s"
    openssl speed -seconds "$SECONDS_PER_TEST" rsa2048
} 2>&1 | tee "$RESULT"

echo
echo "=== RSA-OAEP functional test ==="

openssl genpkey \
    -algorithm RSA \
    -pkeyopt rsa_keygen_bits:2048 \
    -out "$WORK_DIR/rsa-private.pem" \
    2>/dev/null

openssl pkey \
    -in "$WORK_DIR/rsa-private.pem" \
    -pubout \
    -out "$WORK_DIR/rsa-public.pem"

printf 'P1-T6 RSA-OAEP test payload' > "$WORK_DIR/plain.txt"

openssl pkeyutl -encrypt \
    -pubin \
    -inkey "$WORK_DIR/rsa-public.pem" \
    -in "$WORK_DIR/plain.txt" \
    -out "$WORK_DIR/ciphertext.bin" \
    -pkeyopt rsa_padding_mode:oaep \
    -pkeyopt rsa_oaep_md:sha256 \
    -pkeyopt rsa_mgf1_md:sha256

openssl pkeyutl -decrypt \
    -inkey "$WORK_DIR/rsa-private.pem" \
    -in "$WORK_DIR/ciphertext.bin" \
    -out "$WORK_DIR/decrypted.txt" \
    -pkeyopt rsa_padding_mode:oaep \
    -pkeyopt rsa_oaep_md:sha256 \
    -pkeyopt rsa_mgf1_md:sha256

cmp "$WORK_DIR/plain.txt" "$WORK_DIR/decrypted.txt"

{
    echo
    echo "RSA-OAEP: encrypt/decrypt round-trip PASS"
    echo "Plaintext and decrypted output match."
} | tee -a "$RESULT"

echo
echo "Results saved to: $RESULT"
echo "SUCCESS: P1-T6 benchmark and functional test completed."
