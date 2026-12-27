# Phase 8 — Kernel Hardening

## KSPP kconfig (P8-T1)
Fragment meta-security-lab/recipes-kernel/linux/linux-yocto/hardening.cfg, ubacen preko
linux-yocto_%.bbappend (SRC_URI file://hardening.cfg; kernel-yocto spaja .cfg).
Primenjeno (potvrdjeno u .config): STACKPROTECTOR_STRONG, FORTIFY_SOURCE, RANDOMIZE_BASE,
STRICT_KERNEL_RWX/MODULE_RWX, INIT_ON_ALLOC/FREE_DEFAULT_ON, SLAB_FREELIST_HARDENED/RANDOM,
BUG_ON_DATA_CORRUPTION, RANDSTRUCT_FULL, LOCKDOWN_LSM (integrity), MODULE_SIG_FORCE,
HARDENED_USERCOPY, RANDOM_KMALLOC_CACHES, SHUFFLE_PAGE_ALLOCATOR, ZERO_CALL_USED_REGS,
GCC_PLUGIN_LATENT_ENTROPY/STACKLEAK, UBSAN_BOUNDS/TRAP, RANDOMIZE_KSTACK_OFFSET,
PAGE_TABLE_CHECK, ARM64_SW_TTBR0_PAN, SECURITY_YAMA, DEFAULT_MMAP_MIN_ADDR, SCHED_CORE.
Iskljuceno: COMPAT, COMPAT_BRK, DEVMEM, PROC_KCORE, LEGACY_TIOCSTI, LDISC_AUTOLOAD,
BINFMT_MISC. Image se gradi i bootuje do login-a.

## kernel-hardening-checker (P8-T2)
Pun izvestaj: docs/phase8-khc.txt. FAIL 96 pre harden-a; ostatak su opravdani izuzeci:
- clang-only: CFI_CLANG, CFI_PERMISSIVE, SHADOW_CALL_STACK, UBSAN_LOCAL_BOUNDS (toolchain=gcc)
- hardver: KASAN_HW_TAGS (nema ARM MTE na emuliranom cortex-a57)
- EFI: EFI_DISABLE_PCI_DMA, RESET_ATTACK_MITIGATION (boot preko -kernel, ne EFI)
- verzija 6.6: SLAB_BUCKETS, PROC_MEM_NO_FORCE, KSTACK_ERASE* (koristimo GCC_PLUGIN_STACKLEAK)
- namerno: LOCKDOWN confidentiality (drzimo integrity zbog /proc demoa), MODULES
  (image koristi module -> MODULE_SIG_FORCE umesto gasenja), STATIC_USERMODEHELPER, WERROR, INET_DIAG

## sysctl (P8-T3)
Recept sysctl-hardening: /etc/sysctl.d/90-kernel-hardening.conf + init.d hook
(sysvinit ne primenjuje sysctl.d sam). Posle reboota aktivno:
kptr_restrict=2, dmesg_restrict=1, yama.ptrace_scope=1; /dev/mem ne postoji (DEVMEM off).

## Leak + KASLR (P8-T4)
/proc/kallsyms _stext:
  kptr_restrict=2 -> 0000000000000000 (skriveno, i za root)
  kptr_restrict=0 -> ffffffdd19810000 (leak, kao u baseline-u)
KASLR po bootovima: BOOT-1 _stext=ffffffdd19810000, BOOT-2=ffffffdb1e010000 -> varira.
Caveat: kaslr-seed entropija pod TCG/-kernel je slaba, ali randomizacija po bootu postoji.

## Limitation: KASLR in the signed boot chain

The KASLR measurements above were taken with `qemu -kernel`, where QEMU supplies the seed.
In the full chain (TF-A -> U-Boot -> signed FIT) the kernel prints `KASLR disabled due to
lack of seed`: Phase 4 removed kaslr-seed from the signed DTB so it is not the same on
every boot, and nothing generates a new one yet. Fix: let U-Boot add a fresh seed.
