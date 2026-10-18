#!/usr/bin/env bash
# P1-T4  Certificate-based messaging with S/MIME.
# HOST signs then encrypts to the TARGET's certificate;
# TARGET decrypts then verifies against the CA.
set -euo pipefail
CA=pki/ca/ca.crt.pem
RCPT_CRT=${RCPT_CRT:-pki/target.crt.pem}      # recipient (target) certificate
RCPT_KEY=${RCPT_KEY:-pki/ca/target.key.pem}   # recipient private key (target side)
SND_CRT=${SND_CRT:-pki/target.crt.pem}        # sender certificate
SND_KEY=${SND_KEY:-pki/ca/target.key.pem}     # sender private key

echo "secret S/MIME payload" > msg.txt

# HOST: sign (content attached) then encrypt to the recipient cert
openssl smime -sign    -in msg.txt          -signer "$SND_CRT" -inkey "$SND_KEY" \
                       -out msg.signed.smime
openssl smime -encrypt -in msg.signed.smime -out msg.enc.smime -aes256 "$RCPT_CRT"

# TARGET: decrypt then verify the signature against the CA
openssl smime -decrypt -in msg.enc.smime    -recip "$RCPT_CRT" -inkey "$RCPT_KEY" \
                       -out msg.signed.back.smime
openssl smime -verify  -in msg.signed.back.smime -CAfile "$CA" -out msg.recovered.txt

echo "== recovered plaintext =="; cat msg.recovered.txt
cmp -s msg.txt msg.recovered.txt && echo "S/MIME: verified + recovered OK"
