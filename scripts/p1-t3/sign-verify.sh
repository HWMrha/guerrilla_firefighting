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

test -r "$CERT" || { echo "ERROR: Missing $CERT"; exit 1; }
test -r "$CA_CERT" || { echo "ERROR: Missing $CA_CERT"; exit 1; }

echo "[1/4] Verify target certificate"
openssl verify -CAfile "$CA_CERT" "$CERT"

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

echo "[2/4] Prepare message and public key on host"
printf 'P1-T3: message signed by target\n' > "$WORK_DIR/message.txt"
openssl x509 -in "$CERT" -pubkey -noout > "$WORK_DIR/target.pub.pem"

echo "[3/4] Copy message to target and sign it there"
scp -P "$SSH_PORT" "$WORK_DIR/message.txt" \
  "$TARGET:/tmp/p1-t3-message.txt"

ssh -p "$SSH_PORT" "$TARGET" \
  "test -r '$TARGET_KEY' &&
   openssl dgst -sha256 -sign '$TARGET_KEY' \
     -out /tmp/p1-t3-message.sig /tmp/p1-t3-message.txt"

scp -P "$SSH_PORT" "$TARGET:/tmp/p1-t3-message.sig" \
  "$WORK_DIR/message.sig"

echo "[4/4] Verify signature on host"
openssl dgst -sha256 \
  -verify "$WORK_DIR/target.pub.pem" \
  -signature "$WORK_DIR/message.sig" \
  "$WORK_DIR/message.txt"

echo "PASS: target signature verified successfully."
