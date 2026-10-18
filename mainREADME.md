# QEMU Security Hardening Lab — Yocto, ARM64 & PKI

A hands-on embedded Linux security project built with **Yocto Project, Kas, QEMU, Trusted Firmware-A (TF-A), OP-TEE, U-Boot, and OpenSSL**.

The project starts by building and booting an ARM64 Linux environment, then develops a practical public-key infrastructure (PKI) workflow between the host and an emulated target. Each task is validated with command-line tests and saved evidence.

> **Current progress:** Phase 0 completed. Phase 1 tasks P1-T1 through P1-T6 implemented and tested.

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

This project explores embedded Linux development and security using an emulated ARM64 platform.

The work is organized into incremental phases:

1. **Platform bring-up:** Configure Yocto and Kas, build the image and SDK, boot Linux in QEMU, and establish host-to-target connectivity.
2. **Cryptography and PKI:** Create a certificate authority, generate a target private key on the target, issue a certificate, test signing and encryption, use S/MIME, enforce certificate revocation, and benchmark symmetric versus asymmetric cryptography.
3. **Further security hardening:** Continue toward secure-world development, verified boot, system-level mitigations, and additional security topics.

The project emphasizes reproducibility, separation between host and target, protected private keys, and observable verification results.

## Architecture

The project targets `qemuarm64-secureboot`, an ARM64 virtual platform intended for secure-platform experimentation.

### Boot chain

The platform boot architecture includes the following components:

```text
QEMU ARM64 Virtual Platform
            |
            v
         TF-A / BL1
            |
            v
         TF-A / BL2
            |
            v
      BL31 / EL3 runtime
            |
            v
       OP-TEE / BL32
            |
            v
        U-Boot / BL33
            |
            v
        Linux Kernel
            |
            v
        Yocto Rootfs
```

TF-A provides early firmware stages, OP-TEE provides a secure-world component, U-Boot acts as the bootloader, and Linux runs with a Yocto-generated root filesystem.

The generated firmware and disk image follow the project's configured QEMU boot workflow.

> **Scope note:** Successfully booting through these components does not, by itself, prove that a complete cryptographically verified chain of trust is configured. Verified-boot configuration and tamper testing are separate security tasks.

### Host and target

The environment has two distinct sides:

- **Host:** Linux/WSL development environment. It contains project source files, build configuration, CA management files, and verification scripts.
- **Target:** Emulated ARM64 Linux running inside QEMU. It holds the target's private key and performs target-side cryptographic operations.

The host connects to the target over SSH and transfers files using SCP. In the PKI workflow, the target's private key stays on the target; only the CSR and public material need to cross to the host.

## Technologies

| Technology | Purpose |
|---|---|
| Yocto Project / Poky | Build a customized embedded Linux image and SDK |
| Kas | Configure and orchestrate Yocto builds |
| QEMU | Emulate the ARM64 target |
| Trusted Firmware-A | Early firmware and platform boot stages |
| OP-TEE | Trusted execution environment / secure world |
| U-Boot | Bootloader |
| OpenSSL | Keys, certificates, signatures, encryption, S/MIME, CRLs, and benchmarking |
| SSH / SCP | Remote access and host-to-target file transfer |
| C and cross-compilation | Validate the target SDK and executable toolchain |

## Phase 0 — Platform Bring-up

**Objective:** Establish a working embedded Linux development and testing environment.

### Work completed

- Set up the Yocto build environment for `qemuarm64-secureboot`.
- Configured Kas to manage the project build.
- Installed the required host-side build dependencies.
- Addressed a BitBake/AppArmor namespace-related issue in the development environment.
- Inspected the effective build configuration using `kas dump`.
- Built the Yocto Linux image and SDK.
- Booted the emulated ARM64 system through its firmware and bootloader stages to a Linux login prompt.
- Configured host-to-target access over the emulated network.
- Verified SSH access and SCP file transfer.
- Cross-compiled a small C smoke-test program using the Yocto SDK and ran it on the target.
- Added a custom `meta-security-lab` layer with the layer configuration and smoke-test recipe/source.

### Phase 0 deliverables

- Yocto/Kas project configuration.
- Custom `meta-security-lab` layer.
- Networking helper: `scripts/net-setup.sh`.
- QEMU launch helper: `scripts/run.sh`.
- Cross-compilation smoke-test example.

Phase 0 provides the working environment used by the subsequent PKI tasks.

## Phase 1 — Cryptography and PKI

**Objective:** Build a certificate-authority workflow and exercise public-key cryptography between the host and target.

### P1-T1 — Create the Certificate Authority

A local Root Certificate Authority (CA) was created using OpenSSL.

Important files include:

```text
pki/
├── ca/
│   ├── ca.crt.pem
│   ├── openssl.cnf
│   ├── openssl-crl.cnf
│   ├── index.txt
│   ├── serial
│   ├── crlnumber
│   ├── crl/
│   ├── newcerts/
│   └── private/
│       └── ca.key.pem
└── openssl-ca.cnf
```

- `ca.crt.pem` is the public Root CA certificate and serves as the trust anchor.
- `private/ca.key.pem` is the CA private key. It is passphrase-protected and must not be committed to Git.
- `index.txt` is the OpenSSL CA database used to track certificate status.
- `serial` and `crlnumber` track certificate issuance and CRL numbering.
- `openssl-crl.cnf` defines how revocation lists are generated.

The CA certificate was used to verify the target certificate successfully before revocation.

### P1-T2 — On-target Key Generation and Certificate Issuance

The target's private key was generated on the emulated target rather than on the host.

The workflow is:

1. Generate the target private key on QEMU.
2. Generate a Certificate Signing Request (CSR) on the target.
3. Transfer only the CSR to the host.
4. Inspect and sign the CSR using the Root CA.
5. Transfer the public certificate to the target.
6. Verify the certificate against the Root CA.

Relevant files include:

```text
pki/
├── ca/
│   └── ca.crt.pem
├── certs/
│   ├── target.crt.pem
│   └── host.crt.pem
└── host/
    ├── host.csr.pem
    └── private/
        └── host.key.pem
```

The target private key is stored on the target at:

```text
/etc/ssl/private/target.key.pem
```

The target certificate can be verified with:

```bash
openssl verify \
  -CAfile pki/ca/ca.crt.pem \
  pki/certs/target.crt.pem
```

Expected result before revocation:

```text
pki/certs/target.crt.pem: OK
```

**Key security property:** The target's private key is not transferred to the host. The CSR can be transferred because it contains the public key and requested identity, not the private key.

### P1-T3 — Raw Signing and Encryption

This task uses low-level OpenSSL operations without a higher-level messaging format.

#### Digital signature

The target signs a message using its private key and SHA-256. The signature and message are transferred to the host, where verification is performed using the public key associated with the target certificate.

The successful verification result is:

```text
Verified OK
```

This demonstrates that the signature matches the message and the corresponding public key.

#### Public-key encryption and decryption

The host extracts the target's public key from its certificate and encrypts a short payload using RSA-OAEP with SHA-256. The ciphertext is transferred to the target, which decrypts it with its private key.

The recovered plaintext is compared with the original payload. A successful `cmp` comparison exits with status zero.

Test scripts:

```text
scripts/p1-t3/
├── README.md
├── sign-verify.sh
└── encrypt-decrypt.sh
```

Run the tests from the repository root:

```bash
./scripts/p1-t3/sign-verify.sh
./scripts/p1-t3/encrypt-decrypt.sh
```

These tests demonstrate signature creation, signature verification, encryption, and decryption. They are foundational cryptographic exercises, not a complete secure messaging protocol.

### P1-T4 — S/MIME Signing and Encryption

This task combines signing and encryption in a standard email-message format.

The host prepares a message, signs it, verifies the signature, and encrypts the signed message for the target using the target's public certificate. The target decrypts the message using its private key and verifies the embedded signature using the CA trust certificate.

The automated workflow is in:

```text
scripts/p1-t4/
├── README.md
├── run.sh
├── message.txt
├── message.signed.eml
├── message.verified.txt
├── message.encrypted.eml
└── evidence/
    └── message.final.txt
```

Run the task while the QEMU target is running and reachable over SSH:

```bash
./scripts/p1-t4/run.sh
```

The completed run reported:

- Host-side signature verification: `Verification successful.`
- The original message text was not visible in the encrypted output.
- The target decrypted the message.
- The target verified the message signature: `Verification successful.`
- The recovered message was transferred back to the host as evidence.

The SHA-256 hash of the recovered message in the completed run was:

```text
99bf55ae110cf35fc72d3e191cd846008872c0d004a03821ad70e2659001e680
```

This hash is a record of that particular message and run, not a universal expected value for every execution.

The exercise demonstrates both confidentiality and authenticity for the tested message: encryption protects its contents, while the signature allows the receiver to verify the signed content.

### P1-T5 — Revocation and CRL Enforcement

A certificate can be correctly signed by a trusted CA and still need to be rejected because it has been revoked. This task demonstrates how a Certificate Revocation List (CRL) communicates that status to a verifier.

The target certificate used by the test is:

```text
pki/certs/target.crt.pem
```

Its serial number is:

```text
3A68BCFD0692CBC7E06EB9DF15C4F2F7308B11FF
```

The certificate was registered in the OpenSSL CA database, revoked with reason `keyCompromise`, and included in the generated CRL:

```text
pki/ca/crl/ca.crl.pem
```

The task-specific files are:

```text
pki/ca/openssl-crl.cnf
scripts/p1-t5/
├── run.sh
└── evidence/
    └── verification.txt
```

Run the verification workflow from the repository root:

```bash
./scripts/p1-t5/run.sh
```

The test performs two checks.

#### Test 1 — Verification without CRL checking

```bash
openssl verify \
  -CAfile pki/ca/ca.crt.pem \
  pki/certs/target.crt.pem
```

Observed result:

```text
pki/certs/target.crt.pem: OK
```

This result confirms that ordinary chain verification succeeds. It does **not** establish that the certificate has not been revoked.

#### Test 2 — Verification with CRL checking

```bash
openssl verify \
  -CAfile pki/ca/ca.crt.pem \
  -CRLfile pki/ca/crl/ca.crl.pem \
  -crl_check \
  pki/certs/target.crt.pem
```

Observed result:

```text
error 23 at 0 depth lookup: certificate revoked
error pki/certs/target.crt.pem: verification failed
```

The verification failure is the expected outcome. It demonstrates that the verifier rejects the certificate when revocation checking is enabled and the CRL contains the certificate's serial number.

The generated CRL includes the target serial number and the revocation reason `Key Compromise`. Its validity period is limited; regenerate it as required when maintaining the lab.

#### Implementation note

The target certificate was originally issued outside the OpenSSL CA database. For P1-T5, its existing identity, serial number, and expiry were registered in that database before revocation. This allowed the exercise to revoke the existing target certificate rather than a different test certificate.

**Important:** `pki/certs/target.crt.pem` is now intentionally revoked. A normal chain verification without CRL checking may still return `OK`; this does not mean the certificate is unrevoked. Any relying application must actually enforce an appropriate revocation policy to reject it.

### P1-T6 — Symmetric versus Asymmetric Benchmark

#### Objective

Compare the performance characteristics of symmetric and asymmetric cryptographic operations using OpenSSL on the host system.

#### Environment

- Platform: WSL/Linux host
- Cryptographic library: OpenSSL 3.x
- Symmetric algorithm: AES-256-CBC
- Asymmetric algorithm: RSA-2048
- RSA encryption padding: OAEP
- OAEP digest: SHA-256
- MGF1 digest: SHA-256

#### Methodology

The benchmark script runs:

- `openssl speed -evp aes-256-cbc` to measure AES-256-CBC throughput.
- `openssl speed rsa2048` to measure RSA-2048 public and private operation performance.
- An RSA-OAEP round-trip test to verify that a plaintext encrypted with the RSA public key can be decrypted correctly with the corresponding private key.

The RSA key used for the functional test is generated temporarily. Temporary test files are removed when the script exits.

#### Results

The benchmark output is saved in `evidence/benchmark.txt`.

AES throughput is reported in bytes per second (displayed using OpenSSL's `k` units), while RSA performance is reported in operations per second. These are different metrics and should not be compared as if they had the same unit.

The RSA-2048 `openssl speed` test measures RSA public and private operations; it is not a direct benchmark of RSA-OAEP encryption and decryption specifically.

#### Functional verification

The script compares the original plaintext with the decrypted output using `cmp`. A successful run reports:

```text
RSA-OAEP: encrypt/decrypt round-trip PASS
```

This confirms that the encrypted test payload was recovered correctly.

#### Reproduction

From the repository root, run:

```bash
./scripts/p1-t6/run.sh
```

The test duration can be configured using the `SECONDS_PER_TEST` environment variable. For example:

```bash
SECONDS_PER_TEST=5 ./scripts/p1-t6/run.sh
```

#### Limitations

- Results depend on the host CPU, operating system, OpenSSL build, and execution environment.
- The benchmark is performed on the host, not on the QEMU target.
- RSA operation throughput and AES byte throughput measure different things.
- The RSA-OAEP test verifies correctness but does not separately measure OAEP encryption/decryption timing.

## Repository Structure

The main project layout is organized around the Yocto build configuration, custom layer, PKI material, and repeatable task scripts.

```text
.
├── kas-project.yml
├── meta-security-lab/
│   ├── conf/
│   └── recipes-example/
│       └── smoke/
├── pki/
│   ├── ca/
│   │   ├── ca.crt.pem
│   │   ├── openssl.cnf
│   │   ├── openssl-crl.cnf
│   │   ├── index.txt
│   │   ├── serial
│   │   ├── crlnumber
│   │   ├── crl/
│   │   │   └── ca.crl.pem
│   │   └── private/
│   │       └── ca.key.pem        # Secret; never commit
│   ├── certs/
│   │   ├── target.crt.pem
│   │   └── host.crt.pem
│   └── host/
│       ├── host.csr.pem
│       └── private/
│           └── host.key.pem     # Secret; never commit
└── scripts/
    ├── net-setup.sh
    ├── run.sh
    ├── p1-t3/
    │   ├── README.md
    │   ├── sign-verify.sh
    │   └── encrypt-decrypt.sh
    ├── p1-t4/
    │   ├── README.md
    │   ├── run.sh
    │   └── evidence/
    ├── p1-t5/
    │   ├── run.sh
    │   └── evidence/
    │       └── verification.txt
    └── p1-t6/
        ├── run.sh
        └── evidence/
            └── benchmark.txt
```

This is a logical overview; generated build artifacts and additional task files may exist locally. Check the actual repository when updating this tree.

Private keys and other sensitive files must be excluded from version control. The repository tree is illustrative and does not imply that every generated file is committed.

## Getting Started

### Prerequisites

- Linux or WSL2 with project files and builds kept inside the Linux filesystem.
- Git and the host dependencies required by Yocto.
- Python and Kas.
- QEMU with ARM64 system-emulation support.
- Sufficient disk space and memory for Yocto builds.
- OpenSSL, SSH, and SCP.
- The project configuration and its referenced Yocto layers.

Yocto host requirements vary by release. See the [Yocto Project documentation](https://docs.yoctoproject.org/) for release-specific requirements.

### Build the image

From the repository root:

```bash
kas build kas-project.yml
```

The initial build may take considerable time. SDK generation and installation depend on the configured Yocto image and SDK workflow.

## Booting the Target

Launch the emulated target using the established Kas/QEMU workflow:

```bash
kas shell kas-project.yml -c "runqemu qemuarm64-secureboot slirp nographic"
```

Wait for Linux to boot to the login prompt. Keep this terminal running while using SSH or SCP from another host terminal.

Do not start multiple QEMU instances against the same writable target disk image simultaneously.

## Host-to-Target Connectivity

The QEMU user-networking configuration forwards the target's SSH port to port `2222` on the host.

Connect from the **host**:

```bash
ssh -p 2222 root@localhost
```

Copy a file from the host to the target:

```bash
scp -P 2222 ./example.txt root@localhost:/tmp/example.txt
```

Copy a file from the target to the host:

```bash
scp -P 2222 root@localhost:/tmp/example.txt /tmp/example.txt
```

These commands assume that the target's SSH service is running and the configured login is available.

**Host versus target:** `localhost:2222` refers to the forwarded port on the host. Run SSH/SCP commands from the host terminal; inside the target, `localhost` refers to the target itself.

### Optional: quick file-transfer check

The `scp` commands above are generic examples (`example.txt` is a placeholder name). They are not required project steps, because the task scripts (P1-T3 to P1-T5) already use `scp` internally to move CSRs, signatures, encrypted messages, and evidence files.

To manually confirm that file transfer works in both directions, run the following from the **host** terminal while QEMU is running:

```bash
echo "test" > example.txt
scp -P 2222 ./example.txt root@localhost:/tmp/example.txt
scp -P 2222 root@localhost:/tmp/example.txt /tmp/returned.txt
cat /tmp/returned.txt
```

Expected output:

```text
test
```

This confirms that a file can be copied from the host to the target and back again.

## Running the Cryptographic Tests

Start QEMU first (required for P1-T3 to P1-T5), then run the scripts from the repository root on the host.

Run P1-T3 — raw signing and encryption:

```bash
./scripts/p1-t3/sign-verify.sh
./scripts/p1-t3/encrypt-decrypt.sh
```

Run P1-T4 — S/MIME signing and encryption:

```bash
./scripts/p1-t4/run.sh
```

Run P1-T5 — certificate revocation and CRL enforcement:

```bash
./scripts/p1-t5/run.sh
```

Run P1-T6 — symmetric versus asymmetric benchmark (host only, QEMU is not required):

```bash
./scripts/p1-t6/run.sh
```

The P1-T4 and P1-T5 workflows use the passphrase-protected CA private key when signing or generating a CRL. OpenSSL prompts for the passphrase in the terminal. Enter it locally and do not store it in this README.

**Note:** P1-T5 intentionally uses an already revoked target certificate. A verification failure containing `certificate revoked` is the expected result of the CRL-enforcement test.

## Security Considerations

- **Never commit private keys or passphrases.** In particular, protect the CA private key and the host private key.
- Keep the target private key on the target. Transfer only public certificates, CSRs, signatures, and encrypted payloads as required.
- A CA certificate is public; its private key is sensitive and must remain protected.
- Do not treat a certificate as unrevoked merely because chain verification passes without CRL checking.
- CRLs expire and must be refreshed and distributed for revocation enforcement to remain current.
- The raw RSA-OAEP test is suitable for a short demonstration payload. Larger messages are normally encrypted with a symmetric cipher, with public-key cryptography used to protect the symmetric key.
- S/MIME signing and encryption tests demonstrate core properties, not a production-ready email deployment.
- Benchmark results from P1-T6 are host-specific and do not represent the performance of the emulated QEMU target or of physical ARM hardware.
- QEMU is an emulation environment. Its results and security guarantees are not automatically equivalent to those of physical ARM hardware.
- A working boot sequence is not proof of a fully verified secure-boot chain; that requires separate configuration and tamper testing.
- Do not commit backups of private keys, temporary secret files, or passphrase material.

## Project Roadmap

| Task | Focus | Status |
|---|---|---|
| Phase 0 | Yocto platform bring-up, QEMU boot, networking, SDK smoke test | Completed |
| P1-T1 | Root CA creation | Completed |
| P1-T2 | On-target key generation and certificate issuance | Completed |
| P1-T3 | Raw signing, verification, encryption, and decryption | Completed |
| P1-T4 | S/MIME signing, encryption, decryption, and verification | Completed |
| P1-T5 | Certificate revocation and CRL enforcement | Completed |
| P1-T6 | Symmetric versus asymmetric benchmark | Completed |
| Later phases | Secure world, verified boot, and broader system hardening | Planned |

The project progresses by adding a specific security property and validating it with a reproducible test.

---

**Purpose of this repository:** Document the practical process of building an embedded Linux target and progressively introducing cryptographic and system-security concepts, with reproducible commands and observable test results.