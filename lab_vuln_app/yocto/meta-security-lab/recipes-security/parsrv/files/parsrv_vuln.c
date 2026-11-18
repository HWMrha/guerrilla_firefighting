/* parsrv_vuln.c — INTENTIONALLY VULNERABLE record parser (lab target).
 * Educational use only, inside the emulator, on your own binary.
 *
 * Reads length-prefixed records from stdin and "processes" them. It contains
 * three realistic, classic bugs that together make a full exploit chain:
 *   BUG 1  stack buffer overflow  (REC_NAME: copies payload into fixed buf)
 *   BUG 2  format string          (REC_LOG : logs payload as a format)
 *   BUG 3  integer overflow -> heap overflow (REC_ALLOC: count*size wraps)
 *
 * Build with NO mitigations (see Makefile) to study the baseline.           */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <stdint.h>
#include "protocol.h"

/* "Hidden" admin routine — never reached on any normal path. Our ret2win goal. */
void admin_shell(void)
{
    puts("[admin] privileged routine reached via control-flow hijack");
    fflush(stdout);
    _exit(42);
}

static uint32_t rd_be32(const uint8_t *p)
{ return (uint32_t)p[0]<<24 | (uint32_t)p[1]<<16 | (uint32_t)p[2]<<8 | p[3]; }

/* read exactly n bytes or die */
static int read_n(uint8_t *buf, size_t n)
{
    size_t got = 0;
    while (got < n) {
        ssize_t r = read(0, buf + got, n - got);
        if (r <= 0) return -1;
        got += (size_t)r;
    }
    return 0;
}

/* BUG 1: fixed 64-byte buffer, copies the WHOLE attacker-controlled length. */
static void handle_name(const uint8_t *payload, uint32_t len)
{
    char name[64];
    memcpy(name, payload, len);          /* <-- no bounds check: stack overflow */
    name[len] = '\0';                    /* (also off-by-one past copy)         */
    printf("name set to: %s\n", name);
}

/* BUG 2: logs the payload using it AS the format string. */
static void handle_log(const char *payload)
{
    printf("log> ");
    printf(payload);                     /* <-- format string: %p/%x/%n         */
    printf("\n");
}

/* BUG 3: count*size can wrap a 32-bit size_t-ish computation -> tiny alloc,
 * then we write count*8 bytes into it -> heap overflow. */
static void handle_alloc(const uint8_t *payload, uint32_t len)
{
    if (len < 4) return;
    uint16_t count = (uint16_t)(payload[0]<<8 | payload[1]);
    uint16_t size  = (uint16_t)(payload[2]<<8 | payload[3]);
    uint32_t total = (uint32_t)count * (uint32_t)size;   /* can overflow */
    uint8_t *table = malloc(total);
    if (!table) { puts("alloc failed"); return; }
    /* write 'count' entries of 8 bytes regardless of 'size' */
    for (uint32_t i = 0; i < count; i++)
        memset(table + i*8, 0x41, 8);    /* <-- overflows when total < count*8 */
    printf("allocated %u entries (total=%u bytes)\n", count, total);
    free(table);
}

int main(void)
{
    setvbuf(stdout, NULL, _IONBF, 0);
    for (;;) {
        uint8_t hdr[5];
        if (read_n(hdr, 5) < 0) break;
        uint8_t  type = hdr[0];
        uint32_t len  = rd_be32(hdr + 1);
        if (type == REC_END) break;

        uint8_t *payload = malloc(len + 1);
        if (!payload) { puts("oom"); break; }
        if (len && read_n(payload, len) < 0) { free(payload); break; }
        payload[len] = '\0';

        switch (type) {
            case REC_NAME:  handle_name(payload, len);               break;
            case REC_LOG:   handle_log((const char *)payload);       break;
            case REC_ALLOC: handle_alloc(payload, len);              break;
            default:        printf("unknown record type %u\n", type);break;
        }
        free(payload);
    }
    puts("done");
    return 0;
}
