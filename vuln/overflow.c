#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>

/* Nikad se ne poziva na legitimnoj putanji. Cilj vezbe (T3) je
 * doci do nje prepisivanjem sacuvane povratne adrese na steku. */
void win(void)
{
    puts("[win] control-flow hijack uspeo");
    system("/bin/sh");
}

void vulnerable(void)
{
    char buf[64];
    /* Trazimo od read() mnogo vise nego sto buf moze da primi.
     * read() poslusno upise sve: preko buf[64] ide sacuvani frame
     * pointer (x29) i sacuvana povratna adresa (x30/LR) koja je na
     * AArch64 spustena na stek u prologu ove funkcije. */
    read(0, buf, 256);
    printf("echo: %s\n", buf);
}

int main(void)
{
    setvbuf(stdout, NULL, _IONBF, 0);
    puts("send me something:");
    vulnerable();
    return 0;
}
