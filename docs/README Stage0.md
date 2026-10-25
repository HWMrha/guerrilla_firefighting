# Phase 0 — Emulated Board & Development Environment (solution)

Reproducible build + bootable, network-reachable QEMU AArch64 target
(`qemuarm64-secureboot`: TF-A + OP-TEE + U-Boot) + a working cross-SDK.

Boot chain: **BL1 (TF-A) → BL2 (TF-A) → BL32 = OP-TEE → BL33 = U-Boot → Linux**.
`flash.bin` is the TF-A FIP that contains BL1..BL33; the rootfs is a
`wic.qcow2` disk (root on `/dev/vda2`).

---

## Host setup (P0-T1)

```bash
# 1. Yocto host dependencies (scarthgap) + tools
sudo apt update
sudo apt install -y gawk wget git diffstat unzip texinfo gcc build-essential \
  chrpath socat cpio python3 python3-pip python3-pexpect xz-utils debianutils \
  iputils-ping python3-git python3-jinja2 python3-subunit zstd liblz4-tool \
  file locales libacl1 qemu-system-arm

# kas (isolated, in PATH)
sudo apt install -y pipx && pipx install kas

# 2. Locale required by BitBake
sudo locale-gen en_US.UTF-8
export LANG=en_US.UTF-8

## Step 3 — Install a MODERN kas (not the apt one)

The apt package is kas 2.6.3 and is too old (no `dump`, breaks). Use pipx:

```bash
sudo apt remove -y kas 2>/dev/null || true
sudo apt install -y pipx
pipx install kas
pipx ensurepath
# reload PATH in the current shell:
source ~/.bashrc ; hash -r
kas --version          # expect 5.x
```

## Step 4 — Put the project in the LINUX filesystem

Never build under `/mnt/c` (slow, breaks permissions). Copy/extract into `~`:

copy phase0 files in the project dir


# 5. Ubuntu 24.04: allow BitBake to create unprivileged user namespaces.
#    (Default AppArmor blocks it -> "User namespaces are not usable by BitBake".)
sudo cp host/apparmor.d-bitbake /etc/apparmor.d/bitbake
sudo apparmor_parser -r /etc/apparmor.d/bitbake
#    Alternative (whole-host, less strict):
#      sudo sysctl -w kernel.apparmor_restrict_unprivileged_userns=0

# 6. Disk + filesystem sanity: need >60 GB, on the Linux FS (never /mnt/c on WSL)
df -h .
kas --version
```
**Acceptance:** `kas --version` prints, and after `kas checkout kas-project.yml`,
`bitbake --version` runs inside `kas shell`.

## Assemble the project (P0-T2)

The layer stack and the empty custom layer are already provided:
`kas-project.yml` + `meta-security-lab/`. Validate resolution:

```bash
kas dump kas-project.yml         # resolves every layer, no missing deps
```
**Acceptance:** `kas dump` succeeds with no missing-dependency errors.

## First image + SDK (P0-T3)

```bash
kas build kas-project.yml                       # builds core-image-base
kas shell kas-project.yml -c "bitbake core-image-base -c populate_sdk"
# metrics
du -sh build/tmp; ls build/tmp/deploy/images/qemuarm64-secureboot/
```
RAM tuning for a 6 GB VM is baked into `kas-project.yml`
(`BB_NUMBER_THREADS=4`, `PARALLEL_MAKE=-j 4`).
**Acceptance:** both builds finish; artifacts under `build/tmp/deploy/`.

## Boot two ways (P0-T4)

```bash
# a) via runqemu
kas shell kas-project.yml -c "runqemu qemuarm64-secureboot slirp nographic"
# b) by hand (every flag documented in scripts/run.sh)
./scripts/run.sh build/tmp/deploy/images/qemuarm64-secureboot
```
Watch the serial log and annotate BL1→BL2→OP-TEE→U-Boot→kernel.
**Acceptance:** login prompt reached both ways.

## Networking, SSH, SCP (P0-T5)

Default is slirp (already in `run.sh`): guest:22 → host:2222.

```bash
ssh -p 2222 root@localhost
echo hi > /tmp/f && scp -P 2222 /tmp/f root@localhost:/tmp/   # from host
```
TAP (bridged, optional): `./scripts/net-setup.sh` or `runqemu ... tap`.
**Acceptance:** SSH login works; an scp'd file appears on the guest.

## Cross-compile smoke test (P0-T6)

Using the SDK (the task's intent):
```bash
./build/tmp/deploy/sdk/poky-*-core-image-base-*-toolchain-*.sh -y -d ~/sdk
. ~/sdk/environment-setup-*                       # sets $CC etc.
$CC meta-security-lab/recipes-example/smoke/files/hello.c -o smoke
scp -P 2222 smoke root@localhost:/tmp/ && ssh -p 2222 root@localhost /tmp/smoke
```
(Or build it in-image: `bitbake smoke` — recipe included.)
**Acceptance:** the cross-built binary prints its message on the target.

---

## Definition of Done
`kas build kas-project.yml` + the `populate_sdk` line builds image and SDK;
the target boots through TF-A/OP-TEE/U-Boot to a login prompt; SSH works from
the host; the SDK cross-compiles `hello.c` into a binary that runs on target.
