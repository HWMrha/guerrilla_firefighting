#!/usr/bin/env bash
# P1-T5  Revoke the target cert, publish a CRL, prove enforcement.
set -euo pipefail
CFG=pki/openssl-ca.cnf
CRT=${1:-pki/target.crt.pem}
CRL=pki/ca/ca.crl.pem

# 1) revoke + regenerate CRL
openssl ca -config "$CFG" -revoke "$CRT"
openssl ca -config "$CFG" -gencrl -out "$CRL"

# chain file = CA cert + CRL, needed for -crl_check
cat pki/ca/ca.crt.pem "$CRL" > pki/ca-and-crl.pem

echo "== WITHOUT CRL checking (expected: OK) =="
openssl verify -CAfile pki/ca/ca.crt.pem "$CRT" || true

echo "== WITH CRL checking (expected: FAIL 'certificate revoked') =="
openssl verify -crl_check -CAfile pki/ca-and-crl.pem "$CRT" || true
