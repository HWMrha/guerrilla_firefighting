# Phase 4: Signed kernel boot with U-Boot FIT verification

## What this phase does

Phase 3 made TF-A verify everything up to U-Boot. Phase 4 extends the chain one step further: U-Boot only boots a kernel and device tree that are packed in a FIT image whose configuration is signed with our key. An unsigned image, a modified image, or a raw kernel Image is rejected and the board resets.

In short:

- U-Boot is built with `CONFIG_FIT_SIGNATURE`. Its only boot command is `bootm 0x50000000; reset`. Legacy images, disk scanning (extlinux/EFI) and the autoboot prompt are disabled, so there is no other way to start a kernel.
- The public key sits in U-Boot's control DTB with `required = "conf"`, which turns "verify if signed" into "refuse unless signed".
- The FIT contains the kernel and the DTB, each with a sha256 hash. One RSA-2048 signature on the configuration covers both hashes and the configuration itself.
- Three boots prove it: the signed FIT boots; an unsigned FIT and a FIT with a single flipped bit in the kernel are rejected with a clear log line.

## Prerequisites

- The project builds and boots as in Phase 0 (`kas build kas-project.yml`, `scripts/run.sh`).
- Phase 3 (TF-A trusted board boot) is in place, so U-Boot itself is verified before it runs.
- Host tools: `sudo apt install -y u-boot-tools device-tree-compiler xxd socat`

All commands run from the repository root:

```bash
D=build/tmp/deploy/images/qemuarm64-secureboot
P=build/phase4/p4
mkdir -p $P/keys phase4/transcripts
```

`build/` is gitignored, so keys and images generated below never reach the repository.

## Files

| Path | Purpose |
|---|---|
| `meta-security-lab/recipes-bsp/u-boot/u-boot/fit-signature.cfg` | U-Boot config fragment: signature checking, single boot command, no legacy images, no autoboot prompt |
| `phase4/qemu-virt.its` | FIT description: kernel + DTB, signed configuration |
| `phase4/virt.dtb` | Kernel DTB: the virt DTB after TF-A and OP-TEE fixups, with the kernel command line in `/chosen/bootargs` |
| `phase4/build-fit.sh` | Builds and signs the FIT |
| `phase4/make-test-fits.sh` | Derives the unsigned and tampered test images |
| `phase4/transcripts/` | Boot logs of the three test cases |
| `scripts/run.sh` | Manual QEMU boot; extra arguments are passed through to QEMU |

## Reproduce

### 1. Build the image with the U-Boot fragment

```bash
kas build kas-project.yml
grep -E "FIT_SIGNATURE|LEGACY_IMAGE|BOOTDELAY|CONFIG_BOOTCOMMAND" build/tmp/work/*/u-boot/*/build*/.config
```

Expected:

```
CONFIG_FIT_SIGNATURE=y
# CONFIG_LEGACY_IMAGE_FORMAT is not set
CONFIG_BOOTDELAY=-2
CONFIG_BOOTCOMMAND="bootm 0x50000000; reset"
```

### 2. Generate a signing key

```bash
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out $P/keys/fit.key
openssl req -batch -new -x509 -key $P/keys/fit.key -out $P/keys/fit.crt -subj /CN=fit
```

### 3. Build and sign the FIT

```bash
IMAGE=$D/Image VIRT_DTB=phase4/virt.dtb KEYDIR=$P/keys KEYNAME=fit OUT=$P/out \
  bash phase4/build-fit.sh
```

The script ends with `signed nodes: / /configurations/conf-1 /images/kernel-1 ...` and `OK: .../fit-signed.itb`.

### 4. Put the public key into U-Boot's control DTB

On the QEMU `virt` machine U-Boot has no DTB of its own. It uses the one QEMU places at 0x40000000, so the key goes into a DTB that QEMU loads with `-dtb`:

```bash
qemu-system-aarch64 -machine virt,secure=on,acpi=off,dumpdtb=$P/qemu.dtb \
  -cpu cortex-a57 -smp 4 -m 1024 -bios $D/flash.bin -nographic
mkimage -F $P/out/fit-signed.itb -k $P/keys -K $P/qemu.dtb -r >/dev/null
dtc -q -I dtb -O dtb -o $P/control.dtb $P/qemu.dtb
fdtget $P/control.dtb /signature/key-fit required
```

The last command must print `conf`. The `dtc` step compacts the DTB from 1 MiB to about 10 KB. TF-A and OP-TEE add their nodes to this DTB in a 1 MiB buffer, and an oversized blob makes TF-A fail with `Invalid Device Tree at 0x40000000: error -3`.

### 5. Create the negative test images

```bash
CONTROL_DTB=$P/control.dtb OUT=$P/out bash phase4/make-test-fits.sh
```

This writes `fit-unsigned.itb` (same kernel and DTB, no signature) and `fit-tampered.itb` (the signed FIT with one bit flipped 64 KiB into the kernel).

### 6. Boot the three cases

The FIT is placed at 0x50000000 with `-device loader`. Where the image comes from is treated as untrusted; only the signature decides. `-no-reboot` makes QEMU exit when U-Boot resets after a rejection.

```bash
for c in signed unsigned tampered; do
  echo "=== $c (exit the signed boot with Ctrl-a x after logging in) ==="
  bash scripts/run.sh $D -no-reboot -dtb $P/control.dtb \
    -device loader,file=$P/out/fit-$c.itb,addr=0x50000000,force-raw=on \
    2>&1 | tee phase4/transcripts/boot-$c.log
done
```

On the signed boot, log in as `root` and run:

```bash
nproc             # 4
ls /dev/tee*      # /dev/tee0 /dev/teepriv0
cat /proc/cmdline # root=/dev/vda2 rw rootwait console=ttyAMA0
```

### 7. Check the result

```bash
grep -HaE 'Invalid Device Tree|Using .conf|Verifying Hash|required signature|Bad (Data )?[Hh]ash|error!|Starting kernel|resetting' phase4/transcripts/*.log
```

## What proves it

| Image | Result | Log lines |
|---|---|---|
| signed | boots | `Verifying Hash Integrity ... sha256,rsa2048:fit+ OK`, `Verifying Hash Integrity ... sha256+ OK`, `Starting kernel ...` |
| unsigned | rejected | `Failed to verify required signature 'key-fit'`, `Bad Data Hash`, `resetting ...` |
| tampered | rejected | `sha256,rsa2048:fit+ OK`, `sha256 error!`, `Bad hash value for 'hash-1' hash node in 'kernel-1' image node`, `resetting ...` |

How to read these:

- **Signed:** `fit+` means the configuration signature verified with key `fit`. `sha256+` means the image data matches the signed hash. The pair appears twice because U-Boot re-verifies the configuration for each image it loads, first the kernel and then the DTB.
- **Unsigned:** there is no signature, and the key is marked required, so U-Boot refuses before touching the kernel.
- **Tampered:** the configuration signature still verifies, because the hashes it covers were not changed. The rejection comes when the kernel data is hashed and no longer matches. This is the design: the signature authenticates the hashes, and the hashes authenticate the data.

The signed boot also shows that the kernel received the DTB from the signed FIT: 4 CPUs (PSCI node from TF-A), `/dev/tee0` (OP-TEE node), and the command line from `/chosen/bootargs`. That means the kernel command line is covered by the signature too.

## Why the configuration is signed, not just the images

If each image carried its own signature, U-Boot could confirm every image is authentic but not that this combination was ever approved. Anyone with several images signed by the same key (an older release, a debug build) could pair an old vulnerable kernel with the current DTB, or point the unsigned configuration at a debug ramdisk, and every individual check would pass. The configuration signature covers the configuration node and the hash of every image it references, so swapping or adding any image breaks it.

It does not stop replay of an older FIT that was itself correctly signed. That needs a version number in the signed configuration and a monotonic counter (eFuse, RPMB) on the device.

## Differences from real hardware

- **Key location:** on real hardware U-Boot's control DTB, and the public key in it, is part of `u-boot.bin`, which TF-A verifies as BL33. Here the key arrives through QEMU's `-dtb`, outside the signed FIP. Anyone who controls the QEMU command line can replace it. This is the emulation limit already described in Phase 3.
- **FIT location:** the FIT is loaded into RAM by QEMU instead of being read from flash or eMMC. This changes nothing about the check, since the storage is untrusted either way.
- **Kernel DTB:** the kernel DTB is a snapshot of what TF-A and OP-TEE produce for this exact QEMU configuration. Changing `-smp`, `-m` or `-cpu` requires regenerating it (see below).

## Regenerating `phase4/virt.dtb`

Only needed if the QEMU machine options or the firmware change.

1. Temporarily set `CONFIG_BOOTDELAY=2` in the fragment and run `kas build kas-project.yml`.
2. Boot with a monitor socket and stop at the U-Boot prompt:

   ```bash
   bash scripts/run.sh $D -no-reboot -dtb $P/control.dtb \
     -device loader,file=$P/out/fit-signed.itb,addr=0x50000000,force-raw=on \
     -monitor unix:/tmp/qmon.sock,server,nowait
   ```

3. From a second terminal, save the DTB that TF-A and OP-TEE left in memory. The path is quoted because the monitor would otherwise parse `/` as division:

   ```bash
   echo "pmemsave 0x40000000 0x100000 \"$PWD/$P/runtime.dtb\"" | socat - UNIX-CONNECT:/tmp/qmon.sock
   ```

4. Clean it up. The KASLR seeds are removed so the signed DTB does not hand the kernel the same seed on every boot:

   ```bash
   dtc -q -I dtb -O dtb -o phase4/virt.dtb $P/runtime.dtb
   fdtput -r phase4/virt.dtb /signature
   fdtput -d phase4/virt.dtb /chosen kaslr-seed 2>/dev/null
   fdtput -d phase4/virt.dtb /chosen rng-seed 2>/dev/null
   fdtput -t s phase4/virt.dtb /chosen bootargs "root=/dev/vda2 rw rootwait console=ttyAMA0"
   ```

5. Set `CONFIG_BOOTDELAY=-2` again and rebuild.
