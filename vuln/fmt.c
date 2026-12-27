#include <stdio.h>
#include <unistd.h>

/* Meta za T4: ovu promenljivu cemo prepisati preko %n. */
unsigned int target = 0;

int main(void)
{
    char buf[256];
    ssize_t n;

    setvbuf(stdout, NULL, _IONBF, 0);
    printf("adresa target = %p\n", (void *)&target);  /* pomoc za T4 */
    puts("say something:");

    n = read(0, buf, sizeof(buf) - 1);
    if (n <= 0) return 1;
    buf[n] = '\0';

    /* BUG: korisnicki ulaz ide kao *format string*. printf tada
     * tumaci %x/%p/%n iz napadacevih podataka. */
    printf(buf);

    return 0;
}
