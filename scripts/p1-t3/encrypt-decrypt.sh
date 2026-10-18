#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT_DIR"

TARGET="${TARGET:-root@localhost}"
SSH_PORT="${SSH_PORT:-2222}"
CERT="pki/certs/target.crt.pem"
CA_CERT="pki/ca/ca.crt.pem"
TARGET_KEY="/etc/ssl/private/target.key.pem"

command -v openssl >/dev/null
command -v ssh >/dev/null
command -v scp >/dev/null
command -v cmp >/dev/null

test -r "$CERT" || { echo "ERROR: Missing $CERT"; exit 1; }
test -r "$CA_CERT" || { echo "ERROR: Missing $CA_CERT"; exit 1; }

echo "[1/5] Verify target certificate"
openssl verify -CAfile "$CA_CERT" "$CERT"

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

echo "[2/5] Extract target public key and prepare payload"
openssl x509 -in "$CERT" -pubkey -noout > "$WORK_DIR/target.pub.pem"
printf 'Secret payload for P1-T3' > "$WORK_DIR/payload.txt"

echo "[3/5] Encrypt payload on host using RSA-OAEP with SHA-256"
openssl pkeyutl -encrypt \
  -pubin \
  -inkey "$WORK_DIR/target.pub.pem" \
  -in "$WORK_DIR/payload.txt" \
  -out "$WORK_DIR/payload.enc" \
  -pkeyopt rsa_padding_mode:oaep \
  -pkeyopt rsa_oaep_md:sha256 \
  -pkeyopt rsa_mgf1_md:sha256

echo "[4/5] Copy ciphertext to target and decrypt there"
scp -P "$SSH_PORT" "$WORK_DIR/payload.enc" \
  "$TARGET:/tmp/p1-t3-payload.enc"

ssh -p "$SSH_PORT" "$TARGET" \
  "openssl pkeyutl -decrypt \
    -inkey '$TARGET_KEY' \
    -in /tmp/p1-t3-payload.enc \
    -out /tmp/p1-t3-payload.dec \
    -pkeyopt rsa_padding_mode:oaep \
    -pkeyopt rsa_oaep_md:sha256 \
    -pkeyopt rsa_mgf1_md:sha256"

scp -P "$SSH_PORT" "$TARGET:/tmp/p1-t3-payload.dec" \
  "$WORK_DIR/payload.dec"

echo "[5/5] Compare original and decrypted payload on host"
cmp "$WORK_DIR/payload.txt" "$WORK_DIR/payload.dec"

echo "PASS: decrypted payload matches the original."
