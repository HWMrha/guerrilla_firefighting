#!/usr/bin/env bash
# P1-T2  Generate the key ON THE TARGET, sign the CSR on the HOST.
# The private key never leaves the target.
#
# TARGET side (run over ssh on the emulated board):
#   openssl genrsa -out /etc/ssl/private/target.key.pem 2048
#   chmod 600 /etc/ssl/private/target.key.pem
#   openssl req -new -key /etc/ssl/private/target.key.pem -sha256 \
#       -subj "/C=RS/O=Security Lab/CN=target.security-lab.local" \
#       -out /tmp/target.csr.pem
#   # copy ONLY the CSR to the host:
#   #   (from host) scp -P 2222 root@localhost:/tmp/target.csr.pem pki/
#
# HOST side (this script): inspect + sign the CSR, produce the certificate.
set -euo pipefail
CFG=pki/openssl-ca.cnf
CSR=${1:-pki/target.csr.pem}
OUT=${2:-pki/target.crt.pem}

echo "== CSR contents =="
openssl req -in "$CSR" -noout -subject -verify

openssl ca -batch -config "$CFG" \
  -extensions v3_leaf \
  -days 375 -notext -md sha256 \
  -in "$CSR" -out "$OUT"

echo "== issued certificate =="
openssl x509 -in "$OUT" -noout -subject -issuer
echo "== verify against CA =="
openssl verify -CAfile pki/ca/ca.crt.pem "$OUT"
echo "Return $OUT to the target:  scp -P 2222 $OUT root@localhost:/etc/ssl/certs/"
