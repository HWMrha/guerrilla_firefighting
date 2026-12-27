#!/usr/bin/env bash
set -euo pipefail

# Run from any directory.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"

DIR="scripts/p1-t4"
EVIDENCE="$DIR/evidence"
TARGET="root@localhost"
PORT=2222

MESSAGE="$DIR/message.txt"
SIGNED="$DIR/message.signed.eml"
VERIFIED="$DIR/message.verified.txt"
ENCRYPTED="$DIR/message.encrypted.eml"

CA_CERT="pki/ca/ca.crt.pem"
HOST_CERT="pki/certs/host.crt.pem"
HOST_KEY="pki/host/private/host.key.pem"
TARGET_CERT="pki/certs/target.crt.pem"

echo "== P1-T4: S/MIME signing and encryption =="

# Check required inputs.
for file in "$MESSAGE" "$CA_CERT" "$HOST_CERT" "$HOST_KEY" "$TARGET_CERT"; do
    if [[ ! -f "$file" ]]; then
        echo "ERROR: Required file not found: $file" >&2
        exit 1
    fi
done

mkdir -p "$EVIDENCE"

echo "[1/7] Signing message on HOST..."
openssl smime -sign \
    -in "$MESSAGE" \
    -text \
    -signer "$HOST_CERT" \
    -inkey "$HOST_KEY" \
    -out "$SIGNED" \
    -outform SMIME

echo "[2/7] Verifying signature on HOST..."
openssl smime -verify \
    -in "$SIGNED" \
    -CAfile "$CA_CERT" \
    -out "$VERIFIED"

echo "[3/7] Encrypting signed message for TARGET..."
openssl smime -encrypt \
    -in "$SIGNED" \
    -out "$ENCRYPTED" \
    -outform SMIME \
    -aes256 \
    "$TARGET_CERT"

if grep -Fq "This is a test message from the host to the target." "$ENCRYPTED"; then
    echo "ERROR: Plaintext was found in the encrypted message." >&2
    exit 1
fi
echo "PASS: Original message text is not visible in encrypted output."

echo "[4/7] Checking SSH connection to TARGET..."
ssh -p "$PORT" "$TARGET" 'true'

echo "[5/7] Transferring message and public certificates..."
scp -P "$PORT" \
    "$ENCRYPTED" \
    "$TARGET_CERT" \
    "$CA_CERT" \
    "$TARGET:/tmp/"

echo "[6/7] Decrypting and verifying on TARGET..."
ssh -p "$PORT" "$TARGET" 'set -e
    openssl smime -decrypt \
        -in /tmp/message.encrypted.eml \
        -recip /tmp/target.crt.pem \
        -inkey /etc/ssl/private/target.key.pem \
        -out /tmp/message.decrypted.eml

    openssl smime -verify \
        -in /tmp/message.decrypted.eml \
        -CAfile /tmp/ca.crt.pem \
        -out /tmp/message.final.txt

    echo "Recovered message SHA-256:"
    sha256sum /tmp/message.final.txt
'

echo "[7/7] Retrieving TARGET evidence..."
scp -P "$PORT" \
    "$TARGET:/tmp/message.final.txt" \
    "$EVIDENCE/message.final.txt"

grep -Fq "This is a test message from the host to the target." \
    "$EVIDENCE/message.final.txt"

echo
echo "SUCCESS: P1-T4 completed."
echo "Recovered message: $EVIDENCE/message.final.txt"
echo "Host verification output: $VERIFIED"
