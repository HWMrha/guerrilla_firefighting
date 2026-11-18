/* parsrv_secure.c — the SAME parser, fixed with GOOD CODE PRACTICES.
 * Same wire format, same features, but every bug from parsrv_vuln.c is closed
 * in source — so it is safe even when compiled with NO mitigation flags.
 *
 * Practices demonstrated:
 *   - validate length against the destination size BEFORE copying
 *   - never pass untrusted data as a format string
 *   - checked integer arithmetic before allocation
 *   - bounded string handling, explicit sizes everywhere                      */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <stdint.h>
#include <errno.h>
#include "protocol.h"

void admin_shell(void)   /* still present, still never called */
{ puts("[admin] privileged routine"); _exit(42); }

static uint32_t rd_be32(const uint8_t *p)
{ return (uint32_t)p[0]<<24 | (uint32_t)p[1]<<16 | (uint32_t)p[2]<<8 | p[3]; }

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

/* FIX 1: reject anything that would not fit; copy a bounded amount. */
static void handle_name(const uint8_t *payload, uint32_t len)
{
    char name[64];
    if (len >= sizeof name) {                 /* leave room for the NUL */
        fprintf(stderr, "name too long (%u), rejected\n", len);
        return;
    }
    memcpy(name, payload, len);
    name[len] = '\0';
    printf("name set to: %s\n", name);
}

/* FIX 2: the payload is DATA, never the format. */
static void handle_log(const char *payload)
{
    printf("log> %s\n", payload);             /* "%s" — payload can't inject */
}

/* FIX 3: checked arithmetic; refuse on overflow; write within bounds. */
static void handle_alloc(const uint8_t *payload, uint32_t len)
{
    if (len < 4) return;
    uint16_t count = (uint16_t)(payload[0]<<8 | payload[1]);
    uint16_t size  = (uint16_t)(payload[2]<<8 | payload[3]);
    const uint32_t ENTRY = 8;
    /* need count*ENTRY bytes; check against a cap and against overflow */
    if (count != 0 && count > MAX_RECORD / ENTRY) {
        fprintf(stderr, "alloc too large, rejected\n");
        return;
    }
    uint32_t need = count * ENTRY;            /* provably no overflow now */
    (void)size;
    uint8_t *table = calloc(count ? count : 1, ENTRY);
    if (!table) { puts("alloc failed"); return; }
    for (uint32_t i = 0; i < count; i++)
        memset(table + i*ENTRY, 0x41, ENTRY); /* always within 'need' */
    printf("allocated %u entries (need=%u bytes)\n", count, need);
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
        if (len > MAX_RECORD) {                /* FIX: global sanity cap */
            fprintf(stderr, "record too large (%u), aborting\n", len);
            break;
        }
        uint8_t *payload = malloc((size_t)len + 1);
        if (!payload) { puts("oom"); break; }
        if (len && read_n(payload, len) < 0) { free(payload); break; }
        payload[len] = '\0';
        switch (type) {
            case REC_NAME:  handle_name(payload, len);              break;
            case REC_LOG:   handle_log((const char *)payload);      break;
            case REC_ALLOC: handle_alloc(payload, len);             break;
            default:        printf("unknown record type %u\n", type);break;
        }
        free(payload);
    }
    puts("done");
    return 0;
}
