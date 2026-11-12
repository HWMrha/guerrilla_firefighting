set pagination off
set confirm off

target remote localhost:1234

add-symbol-file build/tmp/deploy/images/qemuarm64-secureboot/optee/tee.elf 0x0e100000

hbreak *0x0e0a1c78
hbreak *0x0e100000

commands 1
  silent
  printf "\n[P2-T5] TF-A BL31 breakpoint hit at 0x0e0a1c78\n"
  continue
end

commands 2
  silent
  printf "\n[P2-T5] OP-TEE entry breakpoint hit at 0x0e100000\n"
  monitor info registers
  x/8i $pc
  stepi
  info registers pc
end

continue
