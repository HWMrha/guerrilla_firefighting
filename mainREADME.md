# QEMU Security Hardening Lab — ARM64, Yocto & PKI

A hands-on embedded Linux security lab focused on public-key infrastructure (PKI), certificate management, cryptographic operations, and revocation testing on an emulated ARM64 Linux target.

The repository contains PKI configuration and task scripts intended to be used with an **existing, working Yocto/QEMU environment**. It does not provide a complete Yocto build configuration or require collaborators to rebuild their existing target image.

> **Current progress:** Phase 0 platform bring-up completed. Phase 1 tasks P1-T1 through P1-T6 implemented and tested in the development environment.

## Table of Contents

- [Project Overview](#project-overview)
- [Architecture](#architecture)
- [Technologies](#technologies)
- [Phase 0 — Platform Bring-up](#phase-0--platform-bring-up)
- [Phase 1 — Cryptography and PKI](#phase-1--cryptography-and-pki)
  - [P1-T1 — Create the Certificate Authority](#p1-t1--create-the-certificate-authority)
  - [P1-T2 — On-target Key Generation and Certificate Issuance](#p1-t2--on-target-key-generation-and-certificate-issuance)
  - [P1-T3 — Raw Signing and Encryption](#p1-t3--raw-signing-and-encryption)
  - [P1-T4 — S/MIME Signing and Encryption](#p1-t4--smime-signing-and-encryption)
  - [P1-T5 — Revocation and CRL Enforcement](#p1-t5--revocation-and-crl-enforcement)
  - [P1-T6 — Symmetric versus Asymmetric Benchmark](#p1-t6--symmetric-versus-asymmetric-benchmark)
- [Repository Structure](#repository-structure)
- [Getting Started](#getting-started)
- [Booting the Target](#booting-the-target)
- [Host-to-Target Connectivity](#host-to-target-connectivity)
- [Running the Cryptographic Tests](#running-the-cryptographic-tests)
- [Security Considerations](#security-considerations)
- [Project Roadmap](#project-roadmap)

## Project Overview

The lab explores practical embedded Linux security using an existing ARM64 Linux target running in QEMU.

The work is divided into two phases:

1. **Platform bring-up:** establish the Yocto/QEMU development environment, boot Linux, configure host-to-target connectivity, and validate the SDK.
2. **Cryptography and PKI:** create a certificate authority, generate a target private key on the target, issue certificates, test signing and encryption, exercise S/MIME, enforce certificate revocation, and benchmark cryptographic operations.

The repository focuses on the PKI configuration and scripts used for Phase 1. The Yocto build tree, build downloads, and other local environment components are managed separately.

## Architecture

The target used during development is an ARM64 Linux system running in QEMU.

The broader platform may include the following boot components, depending on the existing image configuration:

```text
QEMU ARM64 Virtual Platform
          |
          v
     TF-A firmware
          |
          v
       OP-TEE
          |
          v
       U-Boot
          |
          v
     Linux Kernel
          |
          v
      Yocto Rootfs
```

The exact boot chain depends on the collaborator's existing platform configuration. This repository does not configure or independently prove a cryptographically verified boot chain.

### Host and target

- **Host:** Linux or WSL environment containing this repository, OpenSSL, PKI configuration, and test scripts.
- **Target:** ARM64 Linux running inside QEMU. The target stores its private key and performs target-side cryptographic operations.

The test workflows use SSH and SCP to transfer the required files. The target private key should remain on the target; only the CSR and public material need to be transferred to the host.

## Technologies

| Technology | Purpose |
|---|---|
| Yocto Project | Embedded Linux image and SDK |
| QEMU | ARM64 target emulation |
| Trusted Firmware-A (TF-A) | Platform firmware, when configured |
| OP-TEE | Trusted execution environment, when configured |
| U-Boot | Bootloader, when configured |
| OpenSSL | Keys, certificates, signatures, encryption, S/MIME, CRLs, and benchmarks |
| SSH / SCP | Host-to-target access and file transfer |
| Bash | Automation and repeatable test workflows |

## Phase 0 — Platform Bring-up

**Objective:** Establish a working embedded Linux environment for security testing.

### Work completed

- Set up the Yocto environment for the development target.
- Built and booted the ARM64 Linux image in QEMU.
- Configured host-to-target connectivity.
- Verified SSH access and SCP file transfer.
- Validated the SDK with a small cross-compilation smoke test.

These activities were completed in the development environment. The build configuration and custom Yocto layer are not part of the currently tracked repository contents.

## Phase 1 — Cryptography and PKI

**Objective:** Build a certificate-authority workflow and test public-key cryptography between the host and target.

### P1-T1 — Create the Certificate Authority

A local Root Certificate Authority (CA) is managed using OpenSSL.

Relevant tracked configuration files:

```text
pki/
└── ca/
    ├── openssl.cnf
    └── openssl-crl.cnf
```

The initialization script is:

```bash
./scripts/10-init-ca.sh
```

It creates the CA files and database when initializing a new CA. The CA private key is passphrase-protected.

Generated CA files include items such as:

- `pki/ca/ca.crt.pem` — public Root CA certificate.
- `pki/ca/private/ca.key.pem` — sensitive CA private key.
- `pki/ca/index.txt` — OpenSSL certificate database.
- `pki/ca/serial` — certificate serial number state.
- `pki/ca/crlnumber` — CRL number state.
- `pki/ca/crl/ca.crl.pem` — generated Certificate Revocation List.

These are runtime artifacts and are not committed to Git.

### P1-T2 — On-target Key Generation and Certificate Issuance

The target's private key is generated on the target rather than on the host.

The workflow is:

1. Generate the target private key on QEMU.
2. Generate a Certificate Signing Request (CSR) on the target.
3. Transfer the CSR to the host.
4. Inspect and sign the CSR using the Root CA.
5. Transfer the public certificate to the target.
6. Verify the certificate against the Root CA.

The script used to initialize the target key and CSR workflow is:

```bash
./scripts/20-target-key-csr.sh
```

The target private key is expected at:

```text
/etc/ssl/private/target.key.pem
```

Once the CA and target certificate files have been created, ordinary certificate-chain verification can be performed with:

```bash
openssl verify \
  -CAfile pki/ca/ca.crt.pem \
  pki/certs/target.crt.pem
```

For a certificate that has not been revoked and is otherwise valid, the expected result is:

```text
pki/certs/target.crt.pem: OK
```

**Key security property:** the target's private key is not transferred to the host. The CSR contains the public key and requested identity, not the private key.

### P1-T3 — Raw Signing and Encryption

This task uses OpenSSL operations without a higher-level messaging format.

#### Digital signature

The target signs a message using its private key and SHA-256. The host verifies the signature using the public key associated with the target certificate.

A successful signature verification reports:

```text
Verified OK
```

#### Public-key encryption and decryption

The host encrypts a short payload using the target's public key with RSA-OAEP and SHA-256. The target decrypts the ciphertext with its private key. The recovered plaintext is compared with the original payload.

Test scripts:

```text
scripts/p1-t3/
├── sign-verify.sh
└── encrypt-decrypt.sh
```

Run them from the repository root:

```bash
./scripts/p1-t3/sign-verify.sh
./scripts/p1-t3/encrypt-decrypt.sh
```

These are foundational cryptographic exercises, not a complete secure messaging protocol.

### P1-T4 — S/MIME Signing and Encryption

This task combines signing and encryption using the S/MIME message format.

The host prepares a message, signs it, verifies the signature, and encrypts the signed message for the target. The target decrypts the message and verifies the signature.

Run the workflow with the QEMU target running and reachable over SSH:

```bash
./scripts/p1-t4/run.sh
```

The workflow requires its message input and the appropriate CA, host, and target certificate/key files. Generated messages and evidence are runtime outputs and should not be assumed to exist in a fresh clone.

The completed development run demonstrated:

- Host-side signature verification.
- Encryption of the signed message.
- Target-side decryption.
- Target-side signature verification.
- Recovery of the message on the host.

This demonstrates the core properties of confidentiality and authenticity for the tested message, not a production-ready email deployment.

### P1-T5 — Revocation and CRL Enforcement

A certificate can be correctly signed by a trusted CA and still need to be rejected because it has been revoked.

The P1-T5 workflow registers the existing target certificate in the OpenSSL CA database, revokes it, generates a CRL, and compares verification with and without revocation checking.

Run:

```bash
./scripts/p1-t5/run.sh
```

Without CRL checking, ordinary chain verification may still succeed:

```text
pki/certs/target.crt.pem: OK
```

With CRL checking enabled, the revoked certificate should be rejected:

```text
error 23 at 0 depth lookup: certificate revoked
error pki/certs/target.crt.pem: verification failed
```

The failure is the expected result of the revocation test.

**Important:** the target certificate used in the completed development run is intentionally revoked. A normal chain verification without CRL checking does not establish that the certificate has not been revoked.

The test uses the passphrase-protected CA private key when needed to generate the CRL. OpenSSL prompts for the passphrase in the terminal.

### P1-T6 — Symmetric versus Asymmetric Benchmark

This task compares cryptographic operations on the host.

The benchmark script:

```bash
./scripts/p1-t6/run.sh
```

uses:

- AES-256-CBC throughput measurements.
- RSA-2048 public and private operation measurements.
- An RSA-OAEP encryption/decryption round-trip test.

For a shorter test run:

```bash
SECONDS_PER_TEST=5 ./scripts/p1-t6/run.sh
```

The RSA test key and temporary test files are generated for the benchmark and cleaned up by the script.

AES throughput is measured in bytes per second, while RSA performance is reported in operations per second. These are different metrics and should not be compared as though they had the same unit.

Results depend on the host CPU, operating system, and OpenSSL build. The benchmark runs on the host, not on the QEMU target.

## Repository Structure

The following tree shows the scripts and configuration files tracked in the current repository. Generated PKI artifacts and evidence may be created locally when the tasks run.

```text
.
├── mainREADME.md
├── .gitignore
├── pki/
│   └── ca/
│       ├── openssl.cnf
│       └── openssl-crl.cnf
└── scripts/
    ├── 10-init-ca.sh
    ├── 20-target-key-csr.sh
    ├── net-setup.sh
    ├── run.sh
    ├── p1-t3/
    │   ├── encrypt-decrypt.sh
    │   └── sign-verify.sh
    ├── p1-t4/
    │   └── run.sh
    ├── p1-t5/
    │   └── run.sh
    └── p1-t6/
        └── run.sh
```

The Yocto build tree and its configuration are maintained separately. This repository does not include a Kas project configuration or the custom Yocto layer.

Private keys, generated certificates, CA database state, CRLs, and test outputs must be treated as runtime artifacts. Private keys and passphrases must never be committed.

## Getting Started

### Prerequisites

- A working Linux or WSL environment.
- Git and Bash.
- OpenSSL.
- SSH and SCP.
- Access to an already working ARM64 Linux target in QEMU for P1-T3, P1-T4, and P1-T5.
- The target's SSH service running and accessible from the host.
- A compatible target environment with the commands required by the scripts.

**You do not need to build Yocto again just to use this repository** if you already have a working target and the required connectivity.

### Clone the repository

```bash
git clone git@github.com:HWMrha/guerrilla_firefighting.git
cd guerrilla_firefighting
```

If you use HTTPS or a different remote, substitute your repository URL.

### Initialize the CA

Review the CA configuration and initialize the CA using:

```bash
./scripts/10-init-ca.sh
```

The CA private key is sensitive. Protect the passphrase and never commit the generated private key or CA database.

If the CA already exists, do not overwrite or recreate it casually. Preserve the CA key and its database state.

## Booting the Target

Start your existing QEMU target using the command and configuration appropriate to your environment.

This repository does not prescribe a `kas build` or QEMU launch command because the Yocto/Kas configuration is maintained separately.

Wait for Linux to boot and keep QEMU running while performing the target-dependent tests.

Do not run multiple QEMU instances against the same writable target disk image simultaneously.

## Host-to-Target Connectivity

The scripts expect SSH access to the target. In the development environment, the host-side forwarded endpoint is:

```text
root@localhost
SSH port: 2222
```

Test the connection from the host:

```bash
ssh -p 2222 root@localhost
```

Copy a file from the host to the target:

```bash
scp -P 2222 ./example.txt root@localhost:/tmp/example.txt
```

Copy a file from the target to the host:

```bash
scp -P 2222 root@localhost:/tmp/example.txt /tmp/returned.txt
```

These commands assume the target's SSH service is running, the root login is available, and the QEMU network forwards host port `2222` to the target's SSH service. If your environment uses a different endpoint, adapt the scripts or their supported environment settings as appropriate.

Run SSH/SCP commands from the host terminal. Inside the target, `localhost` refers to the target itself.

## Running the Cryptographic Tests

Start the existing QEMU target first for P1-T3 through P1-T5. Run the scripts from the repository root on the host.

P1-T3 — raw signing and encryption:

```bash
./scripts/p1-t3/sign-verify.sh
./scripts/p1-t3/encrypt-decrypt.sh
```

P1-T4 — S/MIME signing and encryption:

```bash
./scripts/p1-t4/run.sh
```

P1-T5 — certificate revocation and CRL enforcement:

```bash
./scripts/p1-t5/run.sh
```

P1-T6 — symmetric versus asymmetric benchmark. QEMU is not required:

```bash
./scripts/p1-t6/run.sh
```

The P1-T4 and P1-T5 workflows may require the passphrase-protected CA private key. OpenSSL prompts for the passphrase; enter it locally and do not store it in this README.

P1-T5 intentionally uses a revoked certificate. A verification failure containing `certificate revoked` is the expected outcome when CRL checking is enabled.

## Security Considerations

- Never commit private keys, passphrases, or backups containing secret material.
- Keep the target private key on the target. Transfer only public certificates, CSRs, signatures, and encrypted payloads as required.
- The CA certificate is public; the CA private key is sensitive and must remain protected.
- Do not treat a certificate as unrevoked merely because verification succeeds without CRL checking.
- CRLs expire and must be refreshed and distributed for revocation enforcement to remain current.
- RSA-OAEP is suitable for short demonstration payloads. Larger messages are normally encrypted with a symmetric cipher, with public-key cryptography used to protect the symmetric key.
- S/MIME tests demonstrate core cryptographic properties, not a production-ready email deployment.
- P1-T6 results are host-specific and do not represent the performance of the QEMU target or physical ARM hardware.
- QEMU emulation is not equivalent to running on physical hardware.
- A successful boot sequence does not by itself prove a complete verified-boot chain. Verified-boot configuration and tamper testing are separate tasks.

## Project Roadmap

| Task | Focus | Status |
|---|---|---|
| Phase 0 | Yocto platform bring-up, QEMU boot, networking, SDK smoke test | Completed in development environment |
| P1-T1 | Root CA creation | Implemented and tested |
| P1-T2 | On-target key generation and certificate issuance | Implemented and tested |
| P1-T3 | Raw signing, verification, encryption, and decryption | Implemented and tested |
| P1-T4 | S/MIME signing, encryption, decryption, and verification | Implemented and tested |
| P1-T5 | Certificate revocation and CRL enforcement | Implemented and tested |
| P1-T6 | Symmetric versus asymmetric benchmark | Implemented and tested |
| Later phases | Secure world, verified boot, and broader system hardening | Planned |

The project progresses by implementing a specific security property and validating it with a repeatable test.
