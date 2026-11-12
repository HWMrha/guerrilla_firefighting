# Phase 5: Key management with PKCS#11 in OP-TEE

## What this phase does

OP-TEE acts as a software HSM. Keys are created and used inside the secure world and never leave it. Normal-world software reaches them through the standard PKCS#11 API:

```
pkcs11-tool / OpenSSL  ->  libckteec (PKCS#11 library)  ->  /dev/tee0  ->  OP-TEE PKCS#11 TA  ->  secure storage
```

`libckteec` turns PKCS#11 calls into TEE client calls. The PKCS#11 TA holds tokens and keys and does the crypto. Token state lives in OP-TEE secure storage: encrypted by OP-TEE, written to the rootfs by `tee-supplicant`.

End result: a token holds an imported key that may sign with SHA-2 but not MD5, and an RSA-4096 key generated inside OP-TEE that never left it, certified by the Phase 1 CA. Both survive a power cycle.

## Prerequisites

- Phases 0 to 4 complete. In particular:
  - the Phase 1 CA exists (`pki/ca/`, `scripts/20-target-key-csr.sh`);
  - the Phase 4 signed FIT, control DTB and keys exist under `build/phase4/p4/`.
- All host commands run from the repository root.

Phase 4 is a hard dependency. `/dev/tee0` only exists because the kernel boots with the runtime DTB from the signed FIT, which carries the `/firmware/optee` node. With QEMU's raw DTB the kernel never finds OP-TEE.

## Files

| Path | Purpose |
|---|---|
| `meta-security-lab/recipes-core/images/core-image-base.bbappend` | Adds the PKCS#11 TA, `pkcs11-tool` and the OpenSSL pkcs11 engine to the image |
| `scripts/boot-signed.sh` | Boots the Phase 4 signed FIT; extra arguments go to QEMU |
| `pki/certs/device.crt.pem` | Certificate issued by the Phase 1 CA for the in-token key |
| `phase5/transcripts/` | Console logs of all steps |

`scripts/boot-signed.sh`:

```bash
#!/usr/bin/env bash
# Boot the Phase 4 signed FIT. Extra arguments are passed to QEMU.
set -euo pipefail
D=${D:-build/tmp/deploy/images/qemuarm64-secureboot}
P=${P:-build/phase4/p4}
exec bash "$(dirname "$0")/run.sh" "$D" -no-reboot -dtb "$P/control.dtb" \
  -device loader,file="$P/out/fit-signed.itb",addr=0x50000000,force-raw=on "$@"
```

## PINs (lab only)

Throwaway test values for this emulated lab token. Do not reuse them anywhere else.

| PIN | Value |
|---|---|
| SO PIN | `1234` |
| User PIN | `4321` |

They are typed at the `pkcs11-tool` prompts, so they do not appear in transcripts or shell history. Every command below with `--login` asks for the User PIN.

## Reproduce

### Step 1: Build the image

```bash
cat meta-security-lab/recipes-core/images/core-image-base.bbappend
# IMAGE_INSTALL:append = " optee-os-ta opensc libp11"

kas build kas-project.yml
grep -iE "optee-client|optee-os-ta|opensc|libp11" \
  build/tmp/deploy/images/qemuarm64-secureboot/core-image-base-qemuarm64-secureboot.rootfs.manifest
```

Expected: all four packages listed.

| Package | Why it is needed |
|---|---|
| `optee-client` | `tee-supplicant`, `libteec`, and `libckteec`, the PKCS#11 library |
| `optee-os-ta` | The PKCS#11 TA file `fd02c9da-306c-48c7-a49c-bbd827ae86ee.ta` in `/lib/optee_armtz` |
| `opensc` | `pkcs11-tool` |
| `libp11` | The OpenSSL pkcs11 engine |

Why `optee-os-ta`: OP-TEE 4.1 in meta-arm builds the PKCS#11 TA (`CFG_PKCS11_TA=y`) but not as an early TA. Only `avb` and `remoteproc` are built into the OP-TEE binary. A TA that is not built in is loaded from the filesystem through `tee-supplicant`, and meta-arm ships those files in the separate `optee-os-ta` package.

Only the rootfs changes, so the Phase 4 signed FIT stays valid. Rebuilding the image also wipes any existing token (see Notes).

### Step 2: Boot

```bash
mkdir -p phase5/transcripts
bash scripts/boot-signed.sh 2>&1 | tee phase5/transcripts/p5-t1-token-init.log
```

Log in as `root`. Leave QEMU with `Ctrl-a x`.

### Step 3 (P5-T1): Initialize the token

```bash
ls /lib/optee_armtz/
pidof tee-supplicant
M=/usr/lib/libckteec.so.0
pkcs11-tool --module $M --list-slots
```

Expected:

- `fd02c9da-306c-48c7-a49c-bbd827ae86ee.ta` is in `/lib/optee_armtz/`;
- `tee-supplicant` has a PID;
- three slots, all `token state: uninitialized`.

The TA exposes three tokens by default (`CFG_PKCS11_TA_TOKEN_COUNT=3`). This guide uses slot 0.

```bash
pkcs11-tool --module $M --slot 0 --init-token --label lab-token      # set SO PIN
pkcs11-tool --module $M --slot 0 --init-pin --login --login-type so  # SO PIN, then new User PIN
pkcs11-tool --module $M --list-slots
pkcs11-tool --module $M --slot 0 --login --list-objects              # User PIN
```

Expected:

```
Slot 0 (0x0): OP-TEE PKCS11 TA - TEE UUID 94e9ab89-4c43-56ea-8b35-45dc07226830
  token label        : lab-token
  token manufacturer : Linaro
  token model        : OP-TEE TA
  token flags        : login required, rng, token initialized, PIN initialized
  pin min/max        : 4/128
```

`--list-objects` prints nothing.

Why:

- `--init-token` creates the token and sets the SO (Security Officer) PIN. The SO administers the token but cannot use keys.
- `--init-pin` logs in as SO and sets the User PIN, which every key operation needs.
- `login required` means no object can be used without it.
- The `TEE UUID` is the OP-TEE instance, not the TA. All three slots belong to the same TA.
- The empty object list after a successful login shows the PIN works and the token is new.

### Step 4 (P5-T2): Import a key with a usage policy

Keep the same session running for steps 4 and 5. Log to a new file only if you reboot.

```bash
ls -l /etc/ssl/private/target.key.pem || { mkdir -p /etc/ssl/private; openssl genrsa -out /etc/ssl/private/target.key.pem 2048; }
pkcs11-tool --module $M --slot 0 -M | grep -iE "md5-rsa|sha256-rsa-pkcs|^ *rsa-pkcs"
```

Expected (among others):

```
  SHA256-RSA-PKCS, keySize={256,4096}, sign, verify
  MD5-RSA-PKCS, keySize={256,4096}, sign, verify
  RSA-PKCS, keySize={256,4096}, encrypt, decrypt, sign, verify
  RSA-PKCS-KEY-PAIR-GEN, keySize={256,4096}, generate_key_pair
```

Why check this first: the token supports MD5 signing. When MD5 is refused later, the refusal has to come from our policy, not from a missing mechanism.

The target key is the Phase 1 on-target key. If the rootfs was rebuilt since Phase 1, the first command generates it again.

```bash
openssl pkey -in /etc/ssl/private/target.key.pem -outform DER -out /tmp/target.key.der
openssl pkey -in /etc/ssl/private/target.key.pem -pubout -out /tmp/target.pub.pem

pkcs11-tool --module $M --slot 0 --login \
  --write-object /tmp/target.key.der --type privkey --id 01 --label target-key \
  --usage-sign --private --sensitive \
  --allowed-mechanisms SHA256-RSA-PKCS,SHA384-RSA-PKCS,SHA512-RSA-PKCS
rm /tmp/target.key.der
```

Expected:

```
Created private key:
Private Key Object; RSA
  label:      target-key
  ID:         01
  Usage:      sign
  Access:     sensitive
```

What the flags do:

- `--usage-sign`: the key may sign, nothing else.
- `--sensitive`: its value can no longer be read from the token.
- `--private`: it is only visible after login.
- `--allowed-mechanisms`: sets `CKA_ALLOWED_MECHANISMS`, the policy. `pkcs11-tool` does not print this attribute, so the tests below are the proof.

Why an allow-list and not just "no MD5": raw `RSA-PKCS` signs whatever DigestInfo the caller hands it. Someone could compute an MD5 hash themselves, wrap it, and get it signed through `RSA-PKCS`. Allowing only hash-and-sign mechanisms with SHA-2, where the token computes the hash itself, closes that path.

Why only `sensitive`: the key existed as a file before the import, so the token cannot honestly mark it `always sensitive` or `never extractable`.

```bash
echo "phase5 test" > /tmp/msg

pkcs11-tool --module $M --slot 0 --login --sign --id 01 -m SHA256-RSA-PKCS -i /tmp/msg -o /tmp/sig.sha256
openssl dgst -sha256 -verify /tmp/target.pub.pem -signature /tmp/sig.sha256 /tmp/msg

pkcs11-tool --module $M --slot 0 --login --sign --id 01 -m MD5-RSA-PKCS -i /tmp/msg -o /tmp/sig.md5
pkcs11-tool --module $M --slot 0 --login --sign --id 01 -m RSA-PKCS -i /tmp/msg -o /tmp/sig.raw
```

Expected:

| Mechanism | Output |
|---|---|
| `SHA256-RSA-PKCS` | `Verified OK` |
| `MD5-RSA-PKCS` | `C_SignInit failed: rv = CKR_KEY_FUNCTION_NOT_PERMITTED (0x68)` |
| `RSA-PKCS` | `C_SignInit failed: rv = CKR_KEY_FUNCTION_NOT_PERMITTED (0x68)` |

Why: the SHA-256 signature is made inside the token and verified outside it with the public key, so the key works. Both forbidden mechanisms fail at `C_SignInit`, before any crypto, with `0x68`, which means "this key is not allowed to do this". A mechanism the token did not support would fail with `CKR_MECHANISM_INVALID` instead.

### Step 5 (P5-T3): Generate a key in the token and certify it

#### 5a. Generate RSA-4096 inside OP-TEE

```bash
pkcs11-tool --module $M --slot 0 --login \
  --keypairgen --key-type rsa:4096 --id 02 --label device-key \
  --usage-sign --private --sensitive
pkcs11-tool --module $M --slot 0 --login --list-objects
```

Generation can take several minutes under QEMU's TCG emulation. Do not interrupt it.

Expected:

```
Private Key Object; RSA
  label:      device-key
  ID:         02
  Usage:      sign
  Access:     sensitive, always sensitive, never extractable, local
Public Key Object; RSA 4096 bits
  label:      device-key
  ID:         02
  Usage:      verify
  Access:     local
```

Why these attributes are the proof that the private key never left the secure world: the TA sets and enforces them, and they cannot be changed.

- `local`: generated inside the token.
- `always sensitive`: its value could never be read.
- `never extractable`: it could never be exported, not even wrapped.

`pkcs11-tool --read-object --type privkey --id 02` fails with `reading private keys not (yet) supported`. That message comes from the tool itself before it asks the token, so it is not evidence.

No mechanism allow-list on this key, because the OpenSSL pkcs11 engine signs with raw `RSA-PKCS`: OpenSSL builds the DigestInfo and the token only does the RSA operation. The T2 policy would break the engine. This is a real trade-off between a strict key policy and OpenSSL compatibility.

#### 5b. Configure the OpenSSL pkcs11 engine

```bash
E=$(ls /usr/lib/engines-3/*pkcs11*.so | head -n 1); echo "engine: $E"

cat > /tmp/p11.cnf <<EOF
openssl_conf = openssl_init
[openssl_init]
engines = engine_section
[engine_section]
pkcs11 = pkcs11_section
[pkcs11_section]
engine_id = pkcs11
dynamic_path = $E
MODULE_PATH = $M
init = 0
EOF

OPENSSL_CONF=/tmp/p11.cnf openssl engine -t pkcs11
```

Expected: the output ends with `[ available ]`.

Why: the config tells OpenSSL where the engine library is (`dynamic_path`) and which PKCS#11 library it should load (`MODULE_PATH`, our `libckteec`). The heredoc is unquoted so the shell fills in `$E` and `$M`.

#### 5c. CSR signed by the in-token key

```bash
OPENSSL_CONF=/tmp/p11.cnf openssl req -new -engine pkcs11 -keyform engine \
  -key "pkcs11:token=lab-token;object=device-key;type=private" \
  -subj "/C=RS/O=Security Lab/CN=device-hsm.security-lab.local" \
  -out /tmp/device.csr.pem

openssl req -in /tmp/device.csr.pem -noout -verify -text | grep -E "verify|Subject:|Public-Key"
```

The engine asks for the User PIN. Expected:

```
Certificate request self-signature verify OK
        Subject: C=RS, O=Security Lab, CN=device-hsm.security-lab.local
                Public-Key: (4096 bit)
```

Why: a CSR is signed by the private key whose public key it contains. `verify OK` means OP-TEE produced that signature through the engine. The PKCS#11 URI selects the key by token label and object label.

#### 5d. Sign the CSR with the Phase 1 CA (host)

Copy the CSR to the host. `scp` failed in this setup (see Troubleshooting), so it was copied as text over the serial console:

1. On the target: `cat /tmp/device.csr.pem`, then copy from `-----BEGIN CERTIFICATE REQUEST-----` to `-----END CERTIFICATE REQUEST-----`.
2. On the host:

   ```bash
   cat > pki/requests/device.csr.pem      # paste, Enter, Ctrl-d
   openssl req -in pki/requests/device.csr.pem -noout -verify -subject
   ```

`verify OK` on the host also proves the copy is intact, since a single changed character breaks the signature.

```bash
bash scripts/20-target-key-csr.sh pki/requests/device.csr.pem pki/certs/device.crt.pem
openssl verify -CAfile pki/ca/ca.crt.pem pki/certs/device.crt.pem
openssl x509 -in pki/certs/device.crt.pem
```

The script asks for the CA key passphrase. Expected: `pki/certs/device.crt.pem: OK`. The last command prints the clean PEM certificate to copy back.

On the target:

```bash
cat > /tmp/device.crt.pem               # paste, Enter, Ctrl-d
```

#### 5e. Close the loop on the target

```bash
openssl x509 -in /tmp/device.crt.pem -pubkey -noout > /tmp/device.pub.pem
pkcs11-tool --module $M --slot 0 --login --sign --id 02 -m SHA256-RSA-PKCS -i /tmp/msg -o /tmp/sig.dev
openssl dgst -sha256 -verify /tmp/device.pub.pem -signature /tmp/sig.dev /tmp/msg

openssl x509 -in /tmp/device.crt.pem -outform DER -out /tmp/device.crt.der
pkcs11-tool --module $M --slot 0 --login --write-object /tmp/device.crt.der --type cert --id 02 --label device-key
pkcs11-tool --module $M --slot 0 --login --list-objects
```

Expected: `Verified OK`, and the object list now also contains:

```
Certificate Object; type = X.509 cert
  label:      device-key
  subject:    DN: C=RS, O=Security Lab, CN=device-hsm.security-lab.local
  ID:         02
```

Why: the token signs with `device-key`, and the signature verifies with the public key taken from the CA-issued certificate. So the certificate belongs to exactly the key that never left OP-TEE. Storing the certificate under the same ID next to the key is the usual PKCS#11 convention, so applications can find the key through its certificate.

### Step 6 (P5-T4): Persistence and storage

#### 6a. Cold restart

Leave QEMU with `Ctrl-a x` and boot again:

```bash
bash scripts/boot-signed.sh 2>&1 | tee phase5/transcripts/p5-t4-persistence.log
```

On the target:

```bash
M=/usr/lib/libckteec.so.0
pkcs11-tool --module $M --slot 0 --login --list-objects
echo "after reboot" > /tmp/msg2
pkcs11-tool --module $M --slot 0 --login --sign --id 02 -m SHA256-RSA-PKCS -i /tmp/msg2 -o /tmp/sig2 && echo "sign after reboot OK"
```

Expected: the certificate, `device-key` (private and public) and `target-key` are all listed, followed by `sign after reboot OK`.

Why a cold restart: `-no-reboot` makes QEMU exit, so this is a full power cycle with nothing left in memory. Everything has to come back from storage.

#### 6b. Where the token is stored

```bash
ps | grep [t]ee-supplicant
D=$(dirname $(find / -name dirf.db 2>/dev/null | head -n 1)); echo "storage: $D"
ls -la $D
hexdump -C $D/dirf.db | head -n 5
grep -r -l -e lab-token -e device-key $D || echo "names not found: content is encrypted"
```

Expected:

- `/usr/sbin/tee-supplicant -d`;
- `storage: /var/lib/tee`;
- a `0700` directory with numbered `0600` files and `dirf.db`;
- binary noise in the hexdump;
- `names not found: content is encrypted`.

Why: with the REE FS backend, OP-TEE encrypts each object in the secure world and hands the ciphertext to `tee-supplicant`, which writes it as plain files. Each numbered file is an object, and `dirf.db` is the encrypted index. Neither the token label nor the key labels appear anywhere in plaintext.

#### 6c. Storage backend and HUK (host)

```bash
OPTEE=$(ls -d build/tmp/work/*/optee-os/4.1.0)
find $OPTEE -name conf.mk | xargs grep -hE "^CFG_REE_FS|^CFG_RPMB_FS" | sort -u
grep -rln "tee_otp_get_hw_unique_key" $OPTEE/git/core/arch/arm/plat-vexpress/ || echo "plat-vexpress has no HUK of its own"
sed -n '/tee_otp_get_hw_unique_key/,/^}/p' $OPTEE/git/core/kernel/otp_stubs.c
```

Expected:

```
CFG_REE_FS=y
CFG_REE_FS_INTEGRITY_RPMB=n
CFG_RPMB_FS=n
plat-vexpress has no HUK of its own
__weak TEE_Result tee_otp_get_hw_unique_key(struct tee_hw_unique_key *hwkey)
{
        memset(&hwkey->data[0], 0, sizeof(hwkey->data));
        return TEE_SUCCESS;
}
```

The next two sections explain what this means.

## Findings

### The fixed HUK

OP-TEE derives its Secure Storage Key from the Hardware Unique Key (HUK), a per-TA key from that, and with it encrypts a random key per file. On real silicon the HUK lives in eFuses, is unique per chip, and is not readable by software.

The QEMU platform (`plat-vexpress`) does not provide a HUK, so the weak stub fills it with zeros. Every OP-TEE instance built for this platform derives the same storage keys, so a copy of `/var/lib/tee` from this disk can be decrypted by any of them. The keys are protected from the normal world at runtime, but they are not bound to the device.

### No rollback protection

Without RPMB (`CFG_REE_FS_INTEGRITY_RPMB=n`) nothing records which version of the storage is current. Someone with access to the disk can restore an older copy of `/var/lib/tee`, for example from before a PIN change or a key deletion, and OP-TEE will accept it. On hardware, RPMB on eMMC provides an authenticated, replay-protected counter for this.

### Early TA vs TA from the filesystem

An early TA is part of the OP-TEE binary (BL32) and is covered by the Phase 3 TBB chain. A TA loaded from `/lib/optee_armtz` is verified by OP-TEE against its built-in TA signing key. With OP-TEE's default development key (`keys/default_ta.pem`, which is public), anyone can sign a TA that OP-TEE accepts. A real device would make the PKCS#11 TA an early TA, or build OP-TEE with a private TA signing key.

## Troubleshooting

Problems hit while building this phase, and what caused them:

| Symptom | Cause | Fix |
|---|---|---|
| `TEEC open session failed ffff0008 from 3`, then `CKR_DEVICE_ERROR` | `TEEC_ERROR_ITEM_NOT_FOUND` from the TEE core: the PKCS#11 TA is neither built into OP-TEE nor present in `/lib/optee_armtz` | Add `optee-os-ta` to the image |
| `head: invalid option -- '1'`, then `pkcs11-tool` prints its usage | Target tools are BusyBox: `head -1` is not accepted, `$M` stayed empty, and `--module` swallowed the next option | Use `head -n 1`, or set `M=/usr/lib/libckteec.so.0` directly |
| `C_Login failed: CKR_PIN_INCORRECT (0xa0)` | SO PIN and User PIN mixed up at a prompt; input is hidden | Retry once carefully. The token counts failures and locks the PIN after several |
| `kex_exchange_identification: read: Connection reset by peer` on `scp` | Not resolved in this phase. `sshd` was running, so the cause is in the connection setup | Copy PEM files over the serial console. Signatures catch copy errors |
| `reading private keys not (yet) supported` | `pkcs11-tool` refuses on its own; the token is never asked | Expected. Use the key attributes as evidence |
| Token gone, slots `uninitialized` | Image was rebuilt: `wic.qcow2`, and with it `/var/lib/tee`, was regenerated | Repeat P5-T1 |

## Notes

- **The token lives on the rootfs.** Any `kas build` that regenerates `wic.qcow2` wipes `/var/lib/tee`. Reboots keep it.
- **Imported key file.** `/etc/ssl/private/target.key.pem` still exists on the target after the import. In real use it would be deleted once the key is in the token.

## Transcripts

| File | Contents |
|---|---|
| `phase5/transcripts/p5-t1-token-init.log` | Token initialization |
| `phase5/transcripts/p5-t2-t3.log` | Key import and policy tests, in-token key generation, CSR, certificate |
| `phase5/transcripts/p5-t4-persistence.log` | Cold restart, signing after restart, storage inspection |
