/* protocol.h — tiny length-prefixed record format parsed by parsrv.
 * Wire format (repeated):  [1B type][4B big-endian length][length B payload]
 * This mirrors how real embedded devices parse telemetry/config blobs. */
#ifndef PROTOCOL_H
#define PROTOCOL_H
#include <stdint.h>
enum rec_type {
    REC_NAME  = 1,   /* payload: a device name string            */
    REC_LOG   = 2,   /* payload: a log line to record            */
    REC_ALLOC = 3,   /* payload: [2B count][2B size] table alloc */
    REC_END   = 0xFF
};
#define MAX_RECORD (1u << 20)   /* 1 MiB sanity cap (the FIXED parser enforces it) */
#endif
