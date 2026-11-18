# parsrv — a serious vulnerable app, its exploits, two kinds of fix, and full Yocto integration

**Scope / ethics.** `parsrv` is an *intentionally* vulnerable record parser user should
build and attack **inside QEMU target**, to learn why mitigations exist
and how to close bugs properly. It targets nothing but itself and is useless
against real software. This is the standard "attack, then defend" exercise that

Everything below was built and run; the exploit results and the protection
matrix are reproduced from actual output, not assumed.

---

## 1. The application

A length-prefixed binary protocol parser — the single most common remote attack
surface on embedded devices.

```
wire record =  [1B type] [4B big-endian length] [length bytes payload]  (repeat; 0xFF = end)
  type 1 REC_NAME   payload -> device name
  type 2 REC_LOG    payload -> log line
  type 3 REC_ALLOC  payload -> [2B count][2B size] table allocation
```

Two source variants (same features, same protocol):
- `parsrv_vuln.c`   — three realistic, classic bugs.
- `parsrv_secure.c` — identical behaviour, every bug fixed **in code**.

### The three bugs (in `parsrv_vuln.c`)
| # | Bug | Where | Primitive |
|---|-----|-------|-----------|
| 1 | **Stack buffer overflow** | `handle_name` copies the whole attacker length into `char name[64]` | overwrite return address |
| 2 | **Format string** | `handle_log` does `printf(payload)` | stack read (`%p`) / write (`%n`) |
| 3 | **Integer overflow → heap overflow** | `handle_alloc`: `count*size` sizes the buffer but `count*8` is written | heap corruption |

---

## 2. Exploiting it (verified on the no-mitigation build)

Build the four combinations:
```bash
cd src && make          # vuln/secure × insecure/hardened
```
Run the exploits:
```bash
python3 ../exploit/exploit.py ./parsrv_vuln_insecure
```
Verified output:
```
[BUG1] ret2admin  rc=42  hijack=True          # offset 72, jumps to admin_shell()
[BUG2] fmt-string leak -> 0x7fff....(nil)...   # %p walks the stack (defeats ASLR)
[BUG3] int/heap overflow rc=-6 glibc=free(): invalid next size   # heap smashed
```

**How the offset was found:**
```bash
readelf -h parsrv_vuln_insecure | grep Type         # EXEC => non-PIE, fixed addrs
nm parsrv_vuln_insecure | grep admin_shell          # target: 0x401276
objdump -d parsrv_vuln_insecure | awk '/<handle_name>:/{p=1}p{print}/\tret/&&p{exit}'
#   sub $0x50,%rsp ; buf = lea -0x40(%rbp)  => buf at rbp-64, saved RIP at rbp+8
#   offset(buf -> saved RIP) = 64 + 8 = 72
```
With a core dump instead of reasoning:
```bash
ulimit -c unlimited; ./parsrv_vuln_insecure < cyclic_input ; \
gdb -q -batch -core=core parsrv_vuln_insecure -ex 'info registers rip'
```
On the AArch64 target use `gdb-multiarch` against QEMU's gdbstub (`runqemu ... gdb`
or `-s -S`); method identical, PC/SP instead of RIP/RSP.

---

## 3. Two ways to prevent it

### (a) GOOD CODE — safe even with NO flags  (`parsrv_secure.c`)
- validate length against the destination **before** copying (`if (len >= sizeof name) reject`)
- never pass untrusted data as a format: `printf("%s", payload)`
- checked arithmetic before allocation; refuse on overflow; `calloc`

### (b) TOOLCHAIN FLAGS — mitigate even BAD code  (Phase 7)
```
-fstack-protector-strong -D_FORTIFY_SOURCE=2 -D_GLIBCXX_ASSERTIONS \
-fPIE -pie -Wl,-z,relro,-z,now -Wl,-z,noexecstack -fstack-clash-protection
# AArch64 also: -mbranch-protection=standard   (BTI + PAC)
# compile-time killer for the format bug: -Werror=format-security
```

### The verified defense matrix (same 3 attacks × 4 binaries)
```
attack                 | vuln+noflags | vuln+flags  | secure+noflags | secure+flags
-----------------------+--------------+-------------+----------------+-------------
overflow (ret2admin)   | HIJACKED     | FORTIFY-stop| rejected(code) | rejected(code)
format string (%p)     | LEAK         | LEAK*       | literal (safe) | literal (safe)
int/heap overflow      | heap-abort   | heap-abort  | safe           | safe
```
Two lessons jump out:
- **Flags are not a substitute for correctness.** `-D_FORTIFY_SOURCE` does *not*
  fix the **integer-overflow** logic bug (only good code does), and it does *not*
  stop the **format-string read** at runtime (*only* `-Werror=format-security`
  at *compile* time does). Flags shine on the contiguous stack overflow.
- **Good code is safe regardless of flags** — the secure build rejects the bad
  input before anything can happen.

Check any binary's protections:
```bash
../exploit/check_protections.sh parsrv_vuln_insecure parsrv_secure_hardened
```

---

## 4. Putting it in the Yocto image — and doing all of it *through* Yocto

Layer `meta-security-lab` (already in kas project) carries two recipes:

```
recipes-security/parsrv/
  parsrv.inc              # shared compile+install
  parsrv-secure_1.0.bb    # GOOD code — keeps ALL default Yocto hardening
  parsrv-vuln_1.0.bb      # BAD code  — strips hardening for THIS package only
  files/{parsrv_vuln.c,parsrv_secure.c,protocol.h}
```

### Add them to the image
In `kas-project.yml` `local_conf_header` (or local.conf):
```
IMAGE_INSTALL:append = " parsrv-secure parsrv-vuln checksec"
```
Rebuild:
```bash
kas build kas-project.yml
```
On the target:
```bash
checksec --file=/usr/bin/parsrv-vuln       # no-PIE, NX off, no RELRO, no canary
checksec --file=/usr/bin/parsrv-secure     # PIE, NX, full RELRO, canary
python3 exploit.py /usr/bin/parsrv-vuln    # BUG1 hijacks; parsrv-secure does not
```

### The key Yocto insight:
Yocto's cross-GCC is built `--enable-default-pie` and `--enable-default-ssp`, and
`security_flags.inc` adds `_FORTIFY_SOURCE=2` + full RELRO. So **every binary in
the image is hardened by default**. That is why `parsrv-vuln_1.0.bb` has to
actively tear the protections down, scoped to itself:
```
SECURITY_CFLAGS = ""                 # drop distro security flags (this recipe)
SECURITY_LDFLAGS = ""
SELECTED_OPTIMIZATION = "-O0 -g -fno-inline"
CFLAGS:append  = " -fno-stack-protector -no-pie -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0"
LDFLAGS:append = " -no-pie -Wl,-z,execstack,-z,norelro"
INSANE_SKIP:${PN} += "execstack"     # tell QA this insecurity is intentional
```
`parsrv-secure_1.0.bb` sets none of that — it inherits the hardened defaults.
That contrast **is** the lesson, expressed in build metadata.

### How each concept maps to a Yocto mechanism
| User want to… | Yocto mechanism |
|---|---|
| ship the app | a **recipe** (`.bb`) with `do_compile`/`do_install` |
| add it to the image | `IMAGE_INSTALL:append` (local.conf / kas / image recipe) |
| harden everything | toolchain defaults + `security_flags.inc` (distro) |
| verify what is shipped | check `SECURITY_CFLAGS`/`CC` via `bitbake -e`, `checksec` on target |
| exempt one package | `SECURITY_CFLAGS:pn-<pkg>` / `SELECTED_OPTIMIZATION` override |
| patch a 3rd-party app's bug | a `.bbappend` adding a patch to `SRC_URI` |
| keep the insecure one out of prod | separate recipe; don't add it to the release image |

Verify the distro hardening is actually on:
```bash
bitbake core-image-base -e | grep '^SECURITY_CFLAGS='
bitbake parsrv-secure     -e | grep '^export CC='      # SECURITY_CFLAGS present
bitbake parsrv-vuln       -e | grep '^export CC='      # SECURITY_CFLAGS absent
```

---

## 5. Files
```
src/parsrv_vuln.c  src/parsrv_secure.c  src/protocol.h  src/Makefile
exploit/exploit.py            exploit/check_protections.sh
yocto/meta-security-lab/...   (layer + two recipes + files)
```
