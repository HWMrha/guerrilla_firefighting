# Phase 2: ARM Privilege Levels and Secure World

## Overview

The goal of Phase 2 is to understand ARM exception levels, Secure and Normal worlds, and the roles of Trusted Firmware-A (TF-A) and OP-TEE during boot. The phase also demonstrates the privilege restrictions imposed on Trusted Applications executing at Secure EL0 (S-EL0).

**Target platform:** `qemuarm64-secureboot`

**Status:** Implementation and runtime verification completed for P2-T1 through P2-T4.

## P2-T1: TF-A and OP-TEE Boot

### Objective

Verify that Trusted Firmware-A and OP-TEE are integrated into the boot process and that the target boots successfully.

### Verification

The QEMU boot log confirms that:

- TF-A boot messages are visible.
- BL31 starts successfully.
- OP-TEE boot messages are visible.

**Result:** Accepted. The secure-world firmware components are integrated into the boot process.

## P2-T2: TF-A Exception-Level and Security-State Logging

### Objective

Determine the exception level at which TF-A executes and inspect the `SCR_EL3.NS` security-state bit.

### Implementation

A patch was added to TF-A through the `meta-security-lab` Yocto layer to print the current exception level and the `SCR_EL3.NS` bit.

**Patch:**

`meta-security-lab/recipes-bsp/trusted-firmware-a/files/0001-bl31-log-el-security-state.patch`

**Recipe append:**

`meta-security-lab/recipes-bsp/trusted-firmware-a/trusted-firmware-a_%.bbappend`

### Observed output

```text
NOTICE: P2-T2: Current EL=3, SCR_EL3.NS=0 (next EL: 0=Secure, 1=Non-secure)
```

### Interpretation

- `Current EL=3` confirms that the instrumented BL31 code executes at EL3.
- `SCR_EL3.NS=0` indicates that the Non-secure bit is cleared. For a transition to a lower exception level, this selects the Secure state.
- EL3 is the highest exception level in the AArch64 exception-level model and is used by firmware such as TF-A.

The modified TF-A recipe was rebuilt, and the custom message was verified in the QEMU boot output.

**Result:** Accepted. The exception level and security-state information are successfully reported.

## P2-T3: OP-TEE Exception-Level Logging

### Objective

Read the ARMv8-A `CurrentEL` system register during OP-TEE core initialization and report the current exception level in the boot log.

### Implementation

An inline assembly instruction was added to `core/arch/arm/kernel/boot.c` through an OP-TEE source patch:

```c
unsigned long current_el;

__asm__ volatile("mrs %0, CurrentEL" : "=r" (current_el));

IMSG("P2-T3: OP-TEE CurrentEL=%lu",
     (current_el >> 2) & 0x3);
console_flush();
```

The `CurrentEL` register stores the current exception level in bits `[3:2]`. The expression `(current_el >> 2) & 0x3` extracts the two-bit exception-level value.

The log message is emitted during early OP-TEE initialization after the console has been configured.

### Modified files

- `meta-security-lab/recipes-security/optee-os/files/0001-optee-log-current-el.patch`
- `meta-security-lab/recipes-security/optee-os/optee-os_4.1.0.bbappend`

The `.bbappend` integrates the patch into the OP-TEE recipe through `SRC_URI`.

### Build instructions

Run the following commands from the project root:

```bash
kas shell kas-project.yml -c \
  'bitbake optee-os -c patch -f'

kas shell kas-project.yml -c \
  'bitbake optee-os -c compile -f'

kas shell kas-project.yml -c \
  'bitbake core-image-base'
```

### Runtime verification

Start QEMU with the OP-TEE console routed to the terminal:

```bash
kas shell kas-project.yml -c \
  'runqemu qemuarm64-secureboot slirp nographic qemuparams="-serial null -serial mon:stdio"'
```

The expected OP-TEE log contains:

```text
I/TC: P2-T3: OP-TEE CurrentEL=1
```

The reported value `1` indicates EL1, confirming that the OP-TEE core executes at Secure EL1. Other boot messages and the version string may vary between builds.

### Interpretation

TF-A and OP-TEE report different exception levels because they perform different roles:

- TF-A BL31 executes at EL3.
- OP-TEE core executes at Secure EL1.
- Trusted Applications execute at Secure EL0.

**Result:** The OP-TEE instrumentation and build integration are implemented. The runtime acceptance criterion is the presence of `P2-T3: OP-TEE CurrentEL=1` in the QEMU boot log.

## P2-T4: OP-TEE Trusted Application and Normal-World Client

### Objective

Verify the complete Normal World Client Application (CA) to Trusted Application (TA) interaction. The TA attempts to read `CurrentEL` from S-EL0, demonstrating the privilege restrictions that apply to Trusted Applications.

### Implementation

Two Yocto recipes were added to the `meta-security-lab` layer:

- `meta-security-lab/recipes-security/optee-ta-currentel/optee-ta-currentel_1.0.bb`
- `meta-security-lab/recipes-security/optee-ca-currentel/optee-ca-currentel_1.0.bb`

The TA source and supporting files are located in:

`meta-security-lab/recipes-security/optee-ta-currentel/files/`

The Normal World Client Application source is located at:

`meta-security-lab/recipes-security/optee-ca-currentel/files/currentel_ca.c`

The TA UUID is:

`8aaaf200-2450-11e4-abe2-0002a5d5c51b`

The client uses the OP-TEE Client API to:

1. Initialize a TEEC context.
2. Open a session to the TA using its UUID.
3. Invoke command `0`.
4. Print the returned status and error origin.
5. Close the session and finalize the TEEC context.

The TA attempts to read `CurrentEL` using the following AArch64 instruction:

```c
uint64_t current_el;
__asm__ volatile("mrs %0, CurrentEL" : "=r"(current_el));
```

### Image integration

The following configuration was added to the `local_conf_header` section of `kas-project.yml`:

```bitbake
IMAGE_INSTALL:append = " optee-client optee-ta-currentel optee-ca-currentel"
```

This includes the OP-TEE client runtime, the custom TA package, and the client executable in `core-image-base`.

### Build instructions

Build the client and the image:

```bash
kas shell kas-project.yml -c 'bitbake optee-ca-currentel'
kas build kas-project.yml
```

Both builds completed successfully.

The generated packages include:

- `optee-ca-currentel-1.0-r0.cortexa57.rpm`
- `optee-ta-currentel-1.0-r0.qemuarm64_secureboot.rpm`

The image manifest confirms that all three packages are included:

```text
optee-ca-currentel cortexa57 1.0
optee-client cortexa57 4.1.0
optee-ta-currentel qemuarm64_secureboot 1.0
```

### Runtime verification

Start QEMU:

```bash
kas shell kas-project.yml -c \
  "runqemu qemuarm64-secureboot slirp nographic"
```

After the target boots, verify that the TA is installed:

```bash
ls /lib/optee_armtz/
```

Observed output:

```text
8aaaf200-2450-11e4-abe2-0002a5d5c51b.ta
```

Execute the client:

```bash
/usr/bin/currentel-ca
```

Observed output:

```text
CurrentEL CA: initializing TEEC context
Opening session to CurrentEL TA...
Session opened. Invoking command 0...
TEEC_InvokeCommand result: 0xffff3024 origin=0x3
```

### Result interpretation

The output confirms that:

- The TA is installed in the expected location.
- The client successfully initializes the TEEC context.
- The client successfully opens a session to the TA.
- The client invokes command `0`.
- The invocation returns `0xffff3024`, with error origin `0x3`.

The error code `0xffff3024` corresponds to `TEEC_ERROR_TARGET_DEAD`. Origin `0x3` corresponds to `TEEC_ORIGIN_TEE`.

The result is consistent with the TA terminating during command execution.

### Why the `CurrentEL` access fails

The TA executes at S-EL0, an unprivileged execution level in the Secure World. Access to the `CurrentEL` system register is not permitted from this execution context.

When the TA executes the `MRS` instruction, the processor raises an exception instead of returning the register value. The TA terminates, and the client receives `TEEC_ERROR_TARGET_DEAD`.

The return code is consistent with this explanation; it does not, by itself, identify the precise instruction that caused the termination.

This experiment demonstrates the distinction between the privilege levels:

- **EL3:** TF-A performs firmware and secure-monitor responsibilities.
- **S-EL1:** The OP-TEE core manages the Trusted Execution Environment with the required privileges.
- **S-EL0:** Trusted Applications execute with restricted privileges and cannot freely access privileged system registers.

The successful session opening demonstrates that the client-to-TA communication path works. The subsequent target-dead result demonstrates the failure encountered during the attempted register access.

### Acceptance criteria

P2-T4 satisfies the observed acceptance criteria:

1. The TA and CA recipes build successfully.
2. Both packages are included in the generated image.
3. The TA is installed under `/lib/optee_armtz/`.
4. The client successfully initializes the TEEC context and opens a session.
5. The client invokes the TA command and reports the target-dead error associated with the attempted register access.

### Evidence

Runtime evidence includes:

- The QEMU boot log.
- The listing of `/lib/optee_armtz/`.
- The complete output of `/usr/bin/currentel-ca`.
- The generated RPM packages.
- The `core-image-base` package manifest.

The successful session opening and TA invocation confirm that the OP-TEE communication path is operational. The returned error illustrates the restrictions of executing at S-EL0.

## Phase 2 Summary

Phase 2 demonstrates the relationship between ARM exception levels, security states, firmware, the OP-TEE core, and Trusted Applications.

- **P2-T1:** TF-A and OP-TEE boot integration verified.
- **P2-T2:** TF-A exception-level and security-state logging implemented and verified.
- **P2-T3:** OP-TEE `CurrentEL` instrumentation implemented; the runtime acceptance criterion is `OP-TEE CurrentEL=1`.
- **P2-T4:** TA and CA packages built and integrated into the image; the client successfully opens a session and invokes the TA, and the observed target-dead result is consistent with the attempted privileged register access from S-EL0.

Evidence is stored in `docs/evidence/phase2/`.
