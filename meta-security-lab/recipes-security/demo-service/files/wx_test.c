#include <stdio.h>
#include <sys/mman.h>
int main(void){
    size_t n = 4096;
    /* 1) direktno RWX mapiranje */
    void *p = mmap(NULL, n, PROT_READ|PROT_WRITE|PROT_EXEC, MAP_PRIVATE|MAP_ANONYMOUS, -1, 0);
    if (p == MAP_FAILED) perror("mmap RWX");
    else printf("mmap RWX: OK\n");
    /* 2) RW pa mprotect +X (klasican W->X) */
    void *q = mmap(NULL, n, PROT_READ|PROT_WRITE, MAP_PRIVATE|MAP_ANONYMOUS, -1, 0);
    if (q == MAP_FAILED){ perror("mmap RW"); return 1; }
    if (mprotect(q, n, PROT_READ|PROT_EXEC) != 0){ perror("mprotect W->X"); return 2; }
    printf("mprotect W->X: OK\n");
    return 0;
}
