# Phase 9 — Userspace Hardening

## T1 — userspace sysctls
/etc/sysctl.d/91-userspace-hardening.conf (sysctl-hardening recept, init.d primenjuje `sysctl --system`):
randomize_va_space=2, yama.ptrace_scope=1, fs.protected_symlinks=1, fs.protected_hardlinks=1,
kernel.unprivileged_bpf_disabled=1. Aktivno i persistentno posle reboota.

## T2 — mount flage + read-only rootfs
IMAGE_FEATURES += "read-only-rootfs"; base-files fstab bbappend:
/var/volatile -> noexec,nosuid,nodev; /proc -> hidepid=2.
Provereno: touch / -> Read-only file system; /var/volatile noexec; /proc hidepid=invisible. Boota normalno.

## T3 — setuid/caps
ROOTFS_POSTPROCESS skida setuid sa su.shadow/newgrp.shadow/busybox.suid/shutdown.sysvinit/halt.sysvinit
(root-only image). Ostaje samo dbus-daemon-launch-helper (opravdano: system D-Bus aktivacija).
getcap -r / prazno (nema file-caps).

## T4 — seccomp
/usr/bin/seccomp_demo (raw seccomp-BPF, no_new_privs, allowlist openat/write/close/exit_group):
upis fajla dozvoljen; execve(/bin/sh) ubijen SIGSYS.

## T5 — re-test (barijere vezane za Fazu 6)
noexec:  cp busybox /var/volatile/drop; ./drop  -> Permission denied (exit 126)
seccomp: /usr/bin/seccomp_demo               -> Bad system call  (exit 159)
