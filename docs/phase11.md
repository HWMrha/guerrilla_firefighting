# Phase 11 - A/B updates (RAUC)

Status: T1-T4 done.

## T1 - A/B partition layout

`meta-security-lab/wic/qemuarm64-ab.wks`, selected with `WKS_FILE` in kas-project.yml.

    vda1  16M   vfat  uboot    U-Boot environment (uboot.env)
    vda2  768M  ext4  rootfsA  slot A
    vda3  768M  ext4  rootfsB  slot B
    vda4  512M  ext4  data     RAUC status, downloaded bundles

wic rewrites /etc/fstab after SELinux labeling and leaves it `unlabeled_t`, so the
partitions use `--no-fstab-update`. The fstab lines and the /uboot and /data mount
points come from the base-files bbappend instead.

## T2 - U-Boot environment shared with Linux

- U-Boot: `CONFIG_ENV_IS_IN_FAT`, file `uboot.env` on virtio 0:1, `CONFIG_ENV_SIZE=0x4000`.
- `uboot-env-image` builds uboot.env with mkenvimage; wic copies it onto vda1.
- `uboot-env-config` installs `/etc/fw_env.config` (`/uboot/uboot.env 0x0000 0x4000`).

Verified on target: `fw_printenv` reads the U-Boot environment and values written with
`fw_setenv` persist across reboot.

## T3 - Signed RAUC bundles

- system.conf: `bootloader=uboot`, slots A=vda2 B=vda3, `bundle-formats=-plain`,
  `check-purpose=codesign`, data on /data.
- Keyring: the Phase 1 root CA (`pki/ca/ca.crt.pem`).
- Signer: a leaf issued by that CA with `extendedKeyUsage=codeSigning`; its key is
  outside the repo.
- Kernel: loop, dm-verity, squashfs with `CONFIG_SQUASHFS_XATTR` (without it SELinux
  refuses to mount the bundle).

A valid bundle installs into the inactive slot and RAUC sets `BOOT_ORDER=B A`.

| bundle        | change                                   | result |
|---------------|------------------------------------------|--------|
| unsigned      | CMS signature removed                    | `Signature size is 0` |
| rogue         | self-signed key outside our CA           | `self-signed certificate` |
| wrong-purpose | cert from our CA without codeSigning EKU | `unsuitable certificate purpose` |
| tampered      | one bit flipped in the payload           | signature OK, dm-verity: `data block 12093 is corrupted` |

RAUC deactivates the target slot before writing, so a half-written slot is never booted.

## T4 - Boot selection and rollback

- `signed-fit` signs kernel + DTB with the Phase 4 key and installs /boot/fitImage on
  every slot. Legacy images stay disabled.
- The A/B logic is the compiled-in default environment (`ab-boot.env`, part of
  u-boot.bin). It picks the slot from BOOT_ORDER, decrements the counter, saves it and
  only then boots the FIT with `root=/dev/vda<N> rauc.slot=<X> panic=5`.
- `CONFIG_ENV_WRITEABLE_LIST`: only BOOT_ORDER, BOOT_A_LEFT and BOOT_B_LEFT are accepted
  from uboot.env.
- `rauc-mark-good` resets the counter after a successful boot.

Results (docs/evidence/phase11/p11-t4-ab-boot.txt):

| test | result |
|------|--------|
| good update | `booting slot B (A_LEFT=3 B_LEFT=2)`, `root=/dev/vda3 rauc.slot=B` |
| broken update (signed, no init) | slot A panics with A_LEFT=2, 1, 0, then slot B boots by itself; RAUC reports A as bad |
| `fw_setenv bootcmd "echo PWNED; reset"` from Linux | ignored by U-Boot |

Two bugs found on the way:

1. U-Boot reads the environment before virtio is probed (`Bad device specification
   virtio 0`), used the defaults and saved them over RAUC's BOOT_ORDER. bootcmd now runs
   `env load` after `virtio scan` and saves only if that load succeeded.
2. The variable whitelist was set as `CONFIG_ENV_FLAGS_LIST_STATIC` in a .cfg fragment.
   In U-Boot 2024.01 this is a C macro (`CFG_ENV_FLAGS_LIST_STATIC`), not a Kconfig
   symbol, so the line was dropped and every stored variable was rejected. Fixed by
   `0001-ab-env-flags.patch`.

Run: `bash scripts/run-ab.sh` (exit: Ctrl-A X, then q).

### Known limitations

- The 4th boot inside one QEMU process hangs at "Starting kernel" (seen twice, cause
  unknown). run-ab.sh starts a new QEMU for every reset, i.e. a power cycle.
- A hang without a kernel panic does not trigger rollback; that needs a hardware watchdog.
- KASLR is inactive in this chain, see docs/phase8.md.
