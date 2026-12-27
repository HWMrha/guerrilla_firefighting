# Phase 3 — Trusted Boot and Chain of Trust

## 1. Overview

This phase implements and tests the Trusted Board Boot (TBB) mechanism provided by Trusted Firmware-A (TF-A).

The objective is to establish a chain of trust in which firmware images are authenticated before execution. The project uses RSA keys, certificates, and image hashes to verify the firmware loaded during the boot process.

The implementation is tested using QEMU on WSL Ubuntu.

### Phase objectives

| Task | Description |
|---|---|
| P3-T1 | Generate and validate cryptographic keys |
| P3-T2 | Enable Trusted Board Boot and certificate generation |
| P3-T3 | Build and boot the signed firmware |
| P3-T4 | Verify rejection of modified firmware and untrusted signing keys |
| P3-T5 | Document the QEMU threat model and limitations |

### Environment

The implementation was developed using:

- WSL2 with Ubuntu 24.04.5 LTS
- Yocto Project Scarthgap
- BitBake 2.8.1
- kas 5.5
- Trusted Firmware-A 2.10.4
- QEMU AArch64, `qemuarm64-secureboot`
- OpenSSL 3.x

Project directory:

```bash
~/projects/guerrilla_firefighting
```

TF-A source directory:

```text
build/tmp/work/qemuarm64_secureboot-poky-linux/trusted-firmware-a/2.10.4/git
```

The boot chain is:

```text
BL1 (TF-A)
  |
  v
BL2 (TF-A)
  |
  v
BL31 (EL3 Runtime Firmware)
  |
  +---- BL32 (OP-TEE)
  |
  v
BL33 (U-Boot)
  |
  v
Linux
```

---

## 2. P3-T1 — Cryptographic Key Generation

### 2.1. Create a dedicated key directory

Private keys must not be stored in the source repository or ordinary build output directories.

Create a separate directory in the user's home directory:

```bash
export KEYDIR="$HOME/.local/share/guerrilla-firefighting/keys/tfa-p3"

mkdir -p "$KEYDIR"
chmod 700 "$KEYDIR"
```

### 2.2. Generate RSA keys

The implementation uses six RSA-2048 private keys:

| Key | Purpose |
|---|---|
| `rot_key.pem` | Root of Trust key |
| `trusted_world_key.pem` | Trusted World key |
| `non_trusted_world_key.pem` | Non-Trusted World key |
| `bl31_key.pem` | BL31 content signing key |
| `bl32_key.pem` | BL32 content signing key |
| `bl33_key.pem` | BL33 content signing key |

Generate the keys:

```bash
openssl genrsa -out "$KEYDIR/rot_key.pem" 2048
openssl genrsa -out "$KEYDIR/trusted_world_key.pem" 2048
openssl genrsa -out "$KEYDIR/non_trusted_world_key.pem" 2048
openssl genrsa -out "$KEYDIR/bl31_key.pem" 2048
openssl genrsa -out "$KEYDIR/bl32_key.pem" 2048
openssl genrsa -out "$KEYDIR/bl33_key.pem" 2048
```

Protect the private keys:

```bash
chmod 600 "$KEYDIR"/*.pem
```

### 2.3. Validate the keys

Check that all private keys are valid:

```bash
for key in "$KEYDIR"/*.pem; do
    echo "Checking $(basename "$key")"
    openssl rsa -in "$key" -check -noout
done
```

Expected result:

```text
RSA key ok
```

Inspect the key directory permissions:

```bash
stat -c '%a %n' "$KEYDIR"
stat -c '%a %n' "$KEYDIR"/*.pem
```

Expected permissions:

- Key directory: `700`
- Private keys: `600`

### 2.4. Record public-key fingerprints

Public-key fingerprints allow the generated keys to be identified and compared without exposing private-key material.

```bash
for key in "$KEYDIR"/*.pem; do
    printf '%s: ' "$(basename "$key")"

    openssl rsa -in "$key" -pubout -outform DER 2>/dev/null \
        | sha256sum
done
```

The generated key set is stored outside the repository.

---

## 3. P3-T2 — Trusted Board Boot Configuration

### 3.1. Enable Trusted Board Boot

TF-A must be built with Trusted Board Boot and Chain of Trust certificate generation enabled.

The relevant build options are:

```text
TRUSTED_BOARD_BOOT=1
GENERATE_COT=1
CREATE_KEYS=0
```

Their purposes are:

- `TRUSTED_BOARD_BOOT=1`: enables firmware authentication.
- `GENERATE_COT=1`: enables generation of the certificate chain.
- `CREATE_KEYS=0`: prevents TF-A from generating new keys and allows the externally generated keys to be used.

The build must use the external keys from:

```text
~/.local/share/guerrilla-firefighting/keys/tfa-p3/
```

The TF-A configuration also uses:

```text
TFA_PLATFORM=qemu
SPD=opteed
```

BL32 is provided by OP-TEE and BL33 is provided by U-Boot.

### 3.2. Verify the effective build configuration

Inspect the TF-A compilation log:

```bash
grep -n -m 5 'TRUSTED_BOARD_BOOT\|GENERATE_COT\|CREATE_KEYS' \
    build/tmp/work/qemuarm64_secureboot-poky-linux/trusted-firmware-a/2.10.4/temp/log.do_compile
```

Verify that the certificate-generation command references the external keys:

```bash
grep -n -m 1 -- '--nt-fw-key' \
    build/tmp/work/qemuarm64_secureboot-poky-linux/trusted-firmware-a/2.10.4/temp/log.do_compile
```

The BL33 key should resolve to:

```text
~/.local/share/guerrilla-firefighting/keys/tfa-p3/bl33_key.pem
```

The build should also use the corresponding keys for BL31 and BL32.

### 3.3. Certificate generation

TF-A's `cert_create` tool generates certificates for the firmware chain of trust.

The relevant certificates include:

| Certificate | Purpose |
|---|---|
| `trusted_key.crt` | Trusted Key Certificate |
| `tb_fw.crt` | Trusted Boot Firmware Certificate |
| `soc_fw_key.crt` | SoC Firmware Key Certificate |
| `soc_fw_content.crt` | SoC Firmware Content Certificate |
| `tos_fw_key.crt` | Trusted OS Firmware Key Certificate |
| `tos_fw_content.crt` | Trusted OS Firmware Content Certificate |
| `nt_fw_key.crt` | Non-Trusted Firmware Key Certificate |
| `nt_fw_content.crt` | Non-Trusted Firmware Content Certificate |

The BL33 content certificate contains the information needed to authenticate the U-Boot image.

The certificate hierarchy associates firmware content with the appropriate signing public keys and ultimately the Root of Trust.

### 3.4. Verify generated certificates

The build output directory is:

```bash
export BUILD="$PWD/build/tmp/work/qemuarm64_secureboot-poky-linux/trusted-firmware-a/2.10.4/build/qemu/release"
```

Inspect the certificates:

```bash
ls -lh "$BUILD"/*.crt
```

Inspect the BL33 content certificate:

```bash
openssl x509 -in "$BUILD/nt_fw_content.crt" -inform DER -text -noout
```

Inspect the Non-Trusted Firmware Key Certificate:

```bash
openssl x509 -in "$BUILD/nt_fw_key.crt" -inform DER -text -noout
```

---

## 4. P3-T3 — Build and Verify the Signed Boot

### 4.1. Build the firmware

Build the TF-A firmware and the configured image using the existing Yocto/kas project configuration.

The resulting firmware artifacts are located under:

```text
build/tmp/work/qemuarm64_secureboot-poky-linux/trusted-firmware-a/