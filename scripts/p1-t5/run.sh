#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"

CRL="pki/ca/crl/ca.crl.pem"
CERT="pki/certs/target.crt.pem"
CA="pki/ca/ca.crt.pem"
EVIDENCE="scripts/p1-t5/evidence/verification.txt"

mkdir -p "$(dirname "$CRL")" "$(dirname "$EVIDENCE")"

echo "[1/4] Generating CRL from the CA database..."
openssl ca \
  -config pki/ca/openssl-crl.cnf \
  -gencrl \
  -out "$CRL"

{
    echo "P1-T5 — Certificate Revocation and CRL Enforcement"
    echo "UTC time: $(date -u '+%Y-%m-%d %H:%M:%S')"
    echo

    echo "=== Revoked certificate ==="
    openssl x509 -in "$CERT" -noout -subject -issuer -serial
    echo

    echo "=== CRL validity ==="
    openssl crl -in "$CRL" -noout -issuer -lastupdate -nextupdate
    echo

    echo "=== Revoked serial number in CRL ==="
    openssl crl -in "$CRL" -noout -text \
      | grep -A 5 "Revoked Certificates"
    echo

    echo "=== Test 1: verification without CRL checking ==="
    openssl verify -CAfile "$CA" "$CERT"
    echo

    echo "=== Test 2: verification with CRL checking ==="
    set +e
    CRL_OUTPUT=$(openssl verify \
      -CAfile "$CA" \
      -CRLfile "$CRL" \
      -crl_check \
      "$CERT" 2>&1)
    CRL_STATUS=$?
    set -e

    printf '%s\n' "$CRL_OUTPUT"
    echo "Exit status: $CRL_STATUS"

    if [ "$CRL_STATUS" -eq 0 ]; then
        echo "FAIL: revoked certificate unexpectedly passed CRL checking"
        exit 1
    fi

    if ! printf '%s\n' "$CRL_OUTPUT" | grep -q "certificate revoked"; then
        echo "FAIL: verification failed, but not for the expected revocation reason"
        exit 1
    fi

    echo
    echo "PASS: certificate passes without CRL checking and is rejected with CRL checking."
} 2>&1 | tee "$EVIDENCE"

echo
echo "[4/4] Evidence saved to $EVIDENCE"
echo "SUCCESS: P1-T5 verification completed."
