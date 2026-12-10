# Phase 10 - systemd sandboxing, W^X i SELinux

## T1 - systemd sandbox

Isti daemon (`demo-daemon`) je pokrenut kroz dva unita. `demo-baseline.service`
nema nikakva ogranicenja, a `demo-hardened.service` koristi DynamicUser,
ProtectSystem=strict, ProtectHome, PrivateTmp, ProtectHostname,
RestrictAddressFamilies=AF_UNIX, CapabilityBoundingSet= i
SystemCallFilter=@system-service ~@privileged ~@obsolete.

    systemd-analyze security demo-baseline.service   9.6 UNSAFE
    systemd-analyze security demo-hardened.service   1.9 OK

## T2 - W^X (MemoryDenyWriteExecute)

`wx-test` pokusava mmap(PROT_WRITE|PROT_EXEC) i mprotect W -> X.

    bez MDWE:                      mmap RWX OK, mprotect W->X OK, exit 0
    MemoryDenyWriteExecute=yes:    oba Permission denied, exit 2

Opcija je ukljucena i u `demo-hardened.service`.

## T3 - SELinux enforcement

Build:
- `DISTRO_FEATURES:append = " acl xattr pam selinux"`, politika `refpolicy-targeted`
- `inherit selinux-image` i `packagegroup-core-selinux` u core-image-base.bbappend
  (labeliranje u build vremenu, bez relabela pri prvom bootu)
- kernel: CONFIG_SECURITY_SELINUX, _BOOTPARAM, _DEVELOP, CONFIG_AUDIT u hardening.cfg
- `BBMASK += "recipes-core/uutils-coreutils/"`: packagegroup trazi `coreutils`,
  a meta-oe je to razresavao na uutils-coreutils, koji zahteva clang-native.
  PREFERRED_RPROVIDER to nije promenio, pa je recept maskiran.

Boot ide sa `selinux=1 enforcing=0`, a enforcing se ukljucuje sa `setenforce 1`.
Boot direktno u enforcing nije cilj ovog taska (read-only rootfs i tmpfs pod
/var/volatile prave denial-e pri bootu).

    Loaded policy name: targeted, Policy MLS status: enabled

### Demo: pogresno labeliran TFTP sadrzaj

Server `in.tftpd` pokrece systemd (`tftp-demo.service`), pa proces radi kao
`system_u:system_r:tftpd_t`. Root direktorijum je `/var/volatile/tftpboot`
(`tftpdir_t`). Fajl je napravljen u /tmp i premesten sa `mv`, pa je zadrzao
labelu `user_tmp_t`. Klijent je tftp-hpa na hostu, preko slirp hostfwd udp 6969 -> 69.

| mod        | labela fajla | rezultat                         |
|------------|--------------|----------------------------------|
| enforcing  | user_tmp_t   | Error code 0: Permission denied  |
| permissive | user_tmp_t   | Received 17 bytes                |
| enforcing  | user_tmp_t   | Permission denied                |
| enforcing  | tftpdir_t    | Received 17 bytes                |

Permissive rezultat pokazuje da DAC nije prepreka (fajl je 644), vec SELinux.

Denial za citanje hello.txt (tftpd_t -> user_tmp_t) se ne loguje, jer ga
pokriva dontaudit pravilo. Dokaz da je blokirao SELinux je permissive/enforcing
kontrola iz tabele.

Usput je nadjen drugi denial, pri pokusaju logovanja preko /dev/log:

    avc: denied { write } for comm="in.tftpd" name="dev-log"
      scontext=system_u:system_r:tftpd_t:s0
      tcontext=system_u:object_r:syslogd_runtime_t:s0 tclass=sock_file

/run/systemd/journal/dev-log ima labelu syslogd_runtime_t umesto devlog_t
(restorecon -n to prijavljuje), pa confined servisi ne mogu da loguju u syslog.

Ispravka: `chcon -t tftpdir_t /var/volatile/tftpboot/hello.txt`.

### Nalaz: labela zavisi od putanje binarnog fajla

tftp-hpa iz meta-networking instalira server kao `/usr/sbin/in.tftpd-hpa`,
a refpolicy `tftp.fc` daje `tftpd_exec_t` samo putanji `/usr/sbin/in.tftpd`.
Fajl je dobio `bin_t`, pa systemd ne bi presao u `tftpd_t` i server bi radio
bez ogranicenja, bez ikakve greske. Ispravka je u `tftp-hpa_%.bbappend`:
binarni fajl se preimenuje u `in.tftpd`, a `in.tftpd-hpa` ostaje kao symlink.
Upstream `tftpd-hpa.socket` je iskljucen jer bi zauzeo UDP 69.

### Ogranicenja

- `/var/volatile` je tmpfs, pa direktorijum i labele nestaju posle reboota.
  Trajno resenje je `semanage fcontext -a -t tftpdir_t '/var/volatile/tftpboot(/.*)?'`
  plus `restorecon`, ili tftp root na perzistentnoj particiji.
- `restorecon` za putanje pod /var/volatile daje `var_t`, jer politika ne zna
  za tu putanju. Zato je za ispravku koriscen `chcon`.
- dev-log socket nastaje sa pogresnom labelom pri svakom bootu.
  `restorecon /run/systemd/journal/dev-log` ga ispravlja samo do reboota.
