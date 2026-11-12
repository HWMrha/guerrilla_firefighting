# P2-T5: Secure-world GDB debugging

## Environment

- Emulator: QEMU, qemuarm64-secureboot
- Debug connection: GDB remote TCP port 1234
- QEMU parameters: -S -s
- TF-A ELF: trusted-firmware-a BL31
- OP-TEE ELF: build/tmp/deploy/images/qemuarm64-secureboot/optee/tee.elf

## Observations

1. GDB breakpoint at TF-A `bl31_main` (0x0e0a1c78) was hit.
2. GDB breakpoint at OP-TEE `_start` (0x0e100000) was hit.
3. At OP-TEE entry, PC was 0x0e100000.
4. The QEMU register monitor reported PSTATE=0x000003c5,
   showing Secure state (S) and EL1h.
5. Initial OP-TEE instructions included:
   - 0x0e100000: mov x19, x0
   - 0x0e100004: mov x20, x1
   - 0x0e100008: mov x21, x2
   - 0x0e10000c: mov x22, x3
6. After executing `stepi` at 0x0e100000, PC advanced to 0x0e100004.

## Conclusion

The TF-A BL31 breakpoint and OP-TEE entry breakpoint were both hit.
Single-stepping at OP-TEE entry confirmed execution of the first instruction
in Secure World at EL1.

## Reproduction

Start QEMU with `-S -s`, then run from the repository root:

    gdb-multiarch -x scripts/p2-t5/trace-secure-world.gdb

The script assumes the TF-A ELF and OP-TEE ELF remain at the paths above.
