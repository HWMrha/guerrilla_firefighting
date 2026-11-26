# Phase 6 — Baseline Exploitation (No Defenses)

Namenski ranjivi programi, iskljucivo u emulatoru (QEMU AArch64), radi
razumevanja odbrana koje se uvode u fazama 7-10.

## Build (P6-T2)
SDK (environment-setup) dolazi vec ocvrsnut (security_flags.inc:
-fstack-protector-strong, -D_FORTIFY_SOURCE=2, -mbranch-protection=standard,
-Werror=format-security). Za defenseless baseline sve je eksplicitno iskljuceno
u vuln/build-baseline.sh: -O0, -fno-stack-protector, -U_FORTIFY_SOURCE
-D_FORTIFY_SOURCE=0, -mbranch-protection=none, -no-pie -fno-pie,
-z execstack (NX off). ASLR ugasen na targetu: kernel.randomize_va_space=0.
checksec: No canary, NX off (GNU_STACK RWE), No PIE.

## Napadi
- overflow.c: read(0, buf[64], 256) -> prelivanje gazi main-ov sacuvani {x29,x30}.
  ret2func: offset do povratne adrese = 72, skok u win() @ 0x4007d8. Dobijen root shell.
- fmt.c: printf(buf) -> format-string. Read preko %p (leak steka/memorije),
  write preko %n u globalnu promenljivu target.

## Mapa: napad -> mitigacija

| Napad | Mitigacija koja ga zaustavlja | Kako | Faza |
|---|---|---|---|
| Stack overflow (ret addr overwrite) | Stack canary (-fstack-protector-strong) | kanar izmedju lokala i {fp,lr}; __stack_chk_fail na epilogu | 7 |
| Stack overflow (read 256 u buf[64]) | FORTIFY_SOURCE | read -> __read_chk zna velicinu buf-a, abort | 7 |
| ret2func (skok na fiksnu win()) | ASLR + PIE | adresa win() randomizovana; fiksni cilj promasuje (treba leak) | 7 (PIE) / 8 (KASLR) |
| ret2func (prepisan LR) | PAC (-mbranch-protection) | potpisan LR; neispravan -> fault na ret | 7 |
| shellcode na steku | NX / DEP (noexecstack) | stek nije izvrsiv; NE zaustavlja ret2func (reuse postojeceg koda) | 7 |
| Format-string %n write | FORTIFY_SOURCE (>=2) | %n u pisivom format stringu -> abort | 7 |
| Format-string (non-literal fmt) | -Werror=format-security | ne kompajlira se; fix: printf("%s", buf) | 7 |

Napomena: NX sam po sebi ne zaustavlja ret2func jer skacemo u postojeci kod,
ne ubacujemo shellcode. Zato je ret2func i izabran kao primer.

# Phase 7 — Toolchain Hardening

## Matrica (P7-T1) — vuln/checksec.sh
baseline (overflow/fmt): PIE NO, NX NO, Canary NO, FORTIFY NO, RELRO partial, BTI/PAC no
hardened (_hard):        PIE yes, NX yes, Canary yes, FORTIFY yes, RELRO full, BTI/PAC yes

## Image-wide (P7-T2/T3)
Hardening je vec image-wide: DISTRO=poky povlaci security_flags.inc
(poky/meta-poky/conf/distro/poky.conf:71). Revizija rootfs-a (busybox, gdb,
gdbserver) potvrdjuje: Canary/FORTIFY/PIE/NX/RELRO full/BTI sve prisutno.
Opravdan izuzetak: vim override-uje jedan flag (vim_9.1.bb) jer bi inace pucao.

## Before/after (P7-T4), ASLR on
| Napad (Faza 6)        | baseline      | hardened                              | mitigacija |
|-----------------------|---------------|---------------------------------------|------------|
| overflow / ret2func   | root shell    | *** buffer overflow detected ***, 134 | FORTIFY (__read_chk); canary; PIE+ASLR |
| format-string %n write| target = 11   | *** invalid %N$ use detected ***, 134 | FORTIFY (__printf_chk); -Werror=format-security (ne kompajlira); PIE+ASLR |
