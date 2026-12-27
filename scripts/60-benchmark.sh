#!/usr/bin/env bash
# P1-T6  Symmetric vs asymmetric cost. Run on HOST and on TARGET, compare.
set -euo pipefail
echo "### uname: $(uname -srm)"
echo "### openssl: $(openssl version)"
echo "--- RSA ---"; openssl speed -seconds 1 rsa2048 rsa4096 2>/dev/null | tail -n +2
echo "--- AES ---"; openssl speed -evp aes-256-gcm -seconds 1 2>/dev/null | tail -n 2
