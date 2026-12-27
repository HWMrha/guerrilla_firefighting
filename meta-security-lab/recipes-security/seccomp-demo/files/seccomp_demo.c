#define _GNU_SOURCE
#include <stddef.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <sys/prctl.h>
#include <sys/syscall.h>
#include <linux/seccomp.h>
#include <linux/filter.h>
#include <linux/audit.h>

static void out(const char *s){ syscall(__NR_write, 1, s, strlen(s)); }

static int install_filter(void){
    struct sock_filter f[] = {
        /* arch mora biti AArch64, inace kill */
        BPF_STMT(BPF_LD|BPF_W|BPF_ABS, offsetof(struct seccomp_data, arch)),
        BPF_JUMP(BPF_JMP|BPF_JEQ|BPF_K, AUDIT_ARCH_AARCH64, 1, 0),
        BPF_STMT(BPF_RET|BPF_K, SECCOMP_RET_KILL_PROCESS),
        /* ucitaj broj syscall-a */
        BPF_STMT(BPF_LD|BPF_W|BPF_ABS, offsetof(struct seccomp_data, nr)),
#define ALLOW(nr) BPF_JUMP(BPF_JMP|BPF_JEQ|BPF_K,(nr),0,1), \
                  BPF_STMT(BPF_RET|BPF_K,SECCOMP_RET_ALLOW)
        ALLOW(__NR_openat),
        ALLOW(__NR_write),
        ALLOW(__NR_close),
        ALLOW(__NR_exit_group),
        ALLOW(__NR_exit),
        ALLOW(__NR_rt_sigreturn),
#undef ALLOW
        /* sve ostalo (ukljucujuci execve) -> kill */
        BPF_STMT(BPF_RET|BPF_K, SECCOMP_RET_KILL_PROCESS),
    };
    struct sock_fprog prog = { .len = (unsigned short)(sizeof(f)/sizeof(f[0])), .filter = f };
    return prctl(PR_SET_SECCOMP, SECCOMP_MODE_FILTER, &prog, 0, 0);
}

int main(void){
    out("[seccomp] no_new_privs + filter\n");
    if (prctl(PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0)) { out("no_new_privs FAIL\n"); return 1; }
    if (install_filter())                        { out("seccomp FAIL\n");      return 1; }

    long fd = syscall(__NR_openat, AT_FDCWD, "/tmp/seccomp_ok.txt",
                      O_WRONLY|O_CREAT|O_TRUNC, 0644);
    if (fd >= 0) {
        syscall(__NR_write, fd, "ok\n", 3);
        syscall(__NR_close, fd);
        out("[seccomp] upis fajla DOZVOLJEN\n");
    } else {
        out("[seccomp] upis fajla nije uspeo\n");
    }

    out("[seccomp] pokusavam execve(/bin/sh) ...\n");
    char *av[] = { "/bin/sh", NULL };
    syscall(__NR_execve, "/bin/sh", av, (char*)NULL);
    out("[seccomp] GRESKA: execve prosao\n");   /* ne bi smelo da se ispise */
    return 0;
}
