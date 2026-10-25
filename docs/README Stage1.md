# Phase 1 — Cryptography Foundations & PKI (solution)

Full PKI in emulation: a root CA issues a certificate to a key generated ON
the target, then raw signing/encryption, S/MIME, and CRL-based revocation.
All scripts verified against OpenSSL 3.x.

Run order (from the project root):

```bash
./scripts/10-init-ca.sh            # P1-T1  create the CA (prompts for a passphrase)
# --- P1-T2: on the TARGET, then bring the CSR to the host ---
#   (target) openssl genrsa -out /etc/ssl/private/target.key.pem 2048
#   (target) openssl req -new -key /etc/ssl/private/target.key.pem \
#              -subj "/C=RS/O=Security Lab/CN=target.security-lab.local" \
#              -out /tmp/target.csr.pem
#   (host)   scp -P 2222 root@localhost:/tmp/target.csr.pem pki/
./scripts/20-target-key-csr.sh pki/target.csr.pem pki/target.crt.pem
#   (host)   scp -P 2222 pki/target.crt.pem root@localhost:/etc/ssl/certs/
./scripts/30-raw-sign-encrypt.sh   # P1-T3  detached signature + pubkey encrypt
./scripts/40-smime.sh              # P1-T4  S/MIME sign+encrypt / decrypt+verify
./scripts/50-revoke-crl.sh pki/target.crt.pem   # P1-T5  revoke + CRL enforcement
./scripts/60-benchmark.sh          # P1-T6  run on host AND on target, compare
```

## P1-T1 — Create the CA
RSA-4096 key (AES-256 passphrase, never committed) + self-signed cert with
`basicConstraints = critical, CA:TRUE` and `keyUsage = keyCertSign, cRLSign`.
**Acceptance:** `openssl x509 -in pki/ca/ca.crt.pem -text` shows CA:TRUE. ✔ verified.

## P1-T2 — On-target key, host-side signing
The private key is generated on the emulated target and never leaves it; only
the CSR travels to the host, which signs it with `openssl ca` (extensions
`v3_leaf`: clientAuth + emailProtection, plus a CRL distribution point).
**Acceptance:** `openssl verify -CAfile pki/ca/ca.crt.pem pki/target.crt.pem` → OK. ✔

## P1-T3 — Raw sign & encrypt
`openssl dgst -sha256 -sign/-verify` for a detached signature; `openssl pkeyutl
-encrypt/-decrypt` with the public key from the certificate.
**Acceptance:** signature verifies; decrypted payload matches the original. ✔

## P1-T4 — S/MIME
Sign (content attached) then encrypt to the recipient certificate; the peer
decrypts then verifies against the CA. Canonical MIME flow (no PEM-format mixups).
**Acceptance:** "Verification successful" and the plaintext is recovered. ✔

## P1-T5 — Revocation & CRL
`openssl ca -revoke` then `-gencrl`. Verify twice: plain (passes) and with
`-crl_check` against `CA cert + CRL` (fails with "certificate revoked").
**Acceptance:** OK without the CRL, rejected once the CRL is consulted. ✔

## P1-T6 — Benchmark & the TCG caveat
`openssl speed rsa2048 rsa4096` and `openssl speed -evp aes-256-gcm` on host and
target. **Interpretation:** the emulated target runs under QEMU's TCG (pure
software translation, no KVM because the secure world is enabled), and there is
no AES-NI / crypto-extension acceleration, so target throughput is
dramatically lower and NOT representative of real i.MX93 silicon — the numbers
show *relative* cost (asymmetric ≫ symmetric), not real-hardware performance.

## Deliverables & VCS hygiene
Commit `pki/openssl-ca.cnf`, `pki/ca/ca.crt.pem` (public), the scripts and this
README. The `.gitignore` keeps every private key, CSR, CRL and message artifact
out of the repository (P1-T1 requirement).

## Definition of Done
CA issues a cert to an on-target key; raw sign/encrypt and S/MIME succeed; a
revoked cert is rejected under CRL checking. All acceptance checks pass. ✔
