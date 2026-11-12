# Phase 4: FIT verification in U-Boot

U-Boot boots exactly one thing: a FIT at 0x50000000 whose configuration is signed by the key in its control DTB. Anything else, unsigned, modified, or a raw kernel Image, ends in `reset`.

## P4-T1: Verified boot in U-Boot

`meta-security-lab/recipes-bsp/u-boot/u-boot/fit-signature.cfg`:

- `CONFIG_FIT_SIGNATURE`, `CONFIG_FIT_VERBOSE`: verify RSA signatures on FIT configurations and log each check.
- `CONFIG_LEGACY_IMAGE_FORMAT` off: no path for unsigned legacy uImages.
- `CONFIG_BOOTSTD_BOOTCOMMAND` off, `CONFIG_BOOTCOMMAND="bootm 0x50000000; reset"`: no bootflow scan of the disk, which would find extlinux/EFI and `booti` a raw Image without any check. A failed verification resets instead of leaving a prompt.
- `CONFIG_BOOTDELAY=-2`: autoboot cannot be interrupted.

### Key provenance

`qemu_arm64_defconfig` uses `CONFIG_OF_BOARD`: U-Boot carries no DTB of its own and uses the one at 0x40000000 that QEMU loads and TF-A and OP-TEE patch. The public key therefore has to be in the DTB QEMU loads. We dump the virt DTB, add the key with `mkimage -K control.dtb -r` (which sets `required = "conf"`), compact it with `dtc`, and pass it with `-dtb`.

On real hardware the control DTB is appended to `u-boot.bin`, which is BL33 and covered by the Phase 3 TBB chain, so swapping the key means breaking a signature. Here the key comes from the QEMU command line, outside the FIP, and whoever controls that command line can substitute their own key. This is the same root-of-trust limit described in P3-T5.

The control DTB has to stay small. TF-A BL2 opens it in a 1 MiB buffer to add `/psci`, and OP-TEE adds `/firmware/optee`. QEMU's dump is already 1 MiB, so with the key added BL2 failed with `Invalid Device Tree at 0x40000000: error -3` (`FDT_ERR_NOSPACE`). Recompiled with `dtc` it is about 10 KB.

## P4-T2: Author and sign a FIT image

`qemu-virt.its` holds the kernel and DTB, each with a sha256 hash, and one configuration `conf-1` whose RSA-2048 signature covers both. `hashed-nodes` in the signed image lists `/`, `/configurations/conf-1` and each image with its hash node.

The DTB in the FIT is not QEMU's raw dump. That dump lacks the nodes firmware adds at boot. With it, Linux came up with one CPU (no PSCI enable method) and no `/dev/tee0`. Instead we use the DTB as TF-A and OP-TEE leave it: stop U-Boot at the prompt (needs `BOOTDELAY` >= 0 temporarily), save guest memory from the QEMU monitor, and clean it up:

```
(qemu) pmemsave 0x40000000 0x100000 "runtime.dtb"

dtc -q -I dtb -O dtb -o virt.dtb runtime.dtb
fdtput -r virt.dtb /signature
fdtput -d virt.dtb /chosen kaslr-seed
fdtput -d virt.dtb /chosen rng-seed
fdtput -t s virt.dtb /chosen bootargs "root=/dev/vda2 rw rootwait console=ttyAMA0"
```

The seeds are removed because a signed DTB would otherwise give the kernel the same KASLR seed on every boot. The kernel command line goes into `/chosen/bootargs`. The U-Boot environment has no `bootargs`, so U-Boot leaves the node alone, and the command line ends up covered by the signature.

Build:

```
IMAGE=<deploy>/Image VIRT_DTB=virt.dtb KEYDIR=<keys, outside the repo> KEYNAME=fit ./build-fit.sh
```

## P4-T3: Enforcement and tamper test

`make-test-fits.sh` derives two negative cases from the signed FIT:

- `fit-unsigned.itb`: same kernel and DTB packed with `mkimage -f auto`, with hashes and no signature, which is what someone without the private key can produce.
- `fit-tampered.itb`: the signed FIT with one bit flipped 64 KiB into the kernel, located through the arm64 Image magic `ARM\x64` at offset 0x38.

`scripts/run.sh` forwards extra arguments to QEMU. `-device loader` places the FIT at 0x50000000; the storage it comes from is treated as untrusted, which is the point of the test. `-no-reboot` makes QEMU exit when U-Boot resets after a rejection.

```
./scripts/run.sh <deploy> -no-reboot -dtb control.dtb \
  -device loader,file=fit-<case>.itb,addr=0x50000000,force-raw=on
```

Transcripts are in `transcripts/`:

| Image | Result | Log |
|---|---|---|
| signed | boots | `sha256,rsa2048:fit+ OK`, `sha256+ OK`, `Starting kernel ...` |
| unsigned | rejected | `Failed to verify required signature 'key-fit'`, `Bad Data Hash`, `resetting ...` |
| tampered | rejected | `sha256,rsa2048:fit+ OK`, `sha256 error!`, `Bad hash value for 'hash-1' hash node in 'kernel-1' image node`, `resetting ...` |

On the signed boot the configuration check appears twice because U-Boot verifies the configuration again for each image it loads (kernel, then FDT). Linux comes up with 4 CPUs, `/dev/tee0`, and the command line from the signed DTB.

In the tampered case the configuration signature still verifies, because the hash values it covers were not touched. The rejection comes when U-Boot hashes the kernel data and the result no longer matches the signed hash: the signature authenticates the hashes, and the hashes authenticate the data.

Enforcement rests on `required = "conf"` in the control DTB. Without it U-Boot only checks signatures that are present, and the unsigned FIT would boot.

## P4-T4: Why the configuration is signed

If each image were signed separately, U-Boot could confirm that every image is authentic, but not that this combination was ever approved. The configuration node, which says which kernel goes with which DTB and ramdisk, would be unprotected. Anyone holding several images signed with the same key (older releases, a debug build, another product on the same key) could:

- pair an old kernel with a known vulnerability with the current DTB (downgrade);
- pair the production kernel with a signed debug ramdisk that drops to a root shell, or a DTB that enables a debug interface;
- edit the unsigned configuration node to point `default` or `kernel` at a different signed image.

Each image would pass its own check, so all of these boot.

Signing the configuration closes that. The signature covers the nodes in `hashed-nodes`: the root, the configuration, and every referenced image with its hash node. Swapping an image, changing what the configuration references, or adding a ramdisk changes the signed data and the check fails.

What it does not cover: replaying a complete older FIT that was itself correctly signed. Preventing that needs a version in the signed configuration and a monotonic counter (eFuse, RPMB) to compare it against.

## Not committed

Keys, `.itb` images, and the dumped/control DTBs live under `build/phase4/` (gitignored).
