#include <stdio.h>
#include <stdint.h>
#include <tee_client_api.h>

#define TA_CURRENTEL_CMD_READ 0

static const TEEC_UUID currentel_ta_uuid = {
    0x8aaaf200, 0x2450, 0x11e4,
    { 0xab, 0xe2, 0x00, 0x02, 0xa5, 0xd5, 0xc5, 0x1b }
};

int main(void)
{
    TEEC_Result res;
    TEEC_Context ctx;
    TEEC_Session session;
    TEEC_Operation op = { 0 };
    uint32_t origin = 0;

    printf("CurrentEL CA: initializing TEEC context\n");

    res = TEEC_InitializeContext(NULL, &ctx);
    if (res != TEEC_SUCCESS) {
        printf("TEEC_InitializeContext failed: 0x%x\n", res);
        return 1;
    }

    printf("Opening session to CurrentEL TA...\n");
    res = TEEC_OpenSession(&ctx, &session, &currentel_ta_uuid,
                           TEEC_LOGIN_PUBLIC, NULL, NULL, &origin);
    if (res != TEEC_SUCCESS) {
        printf("TEEC_OpenSession failed: 0x%x origin=0x%x\n",
               res, origin);
        TEEC_FinalizeContext(&ctx);
        return 2;
    }

    printf("Session opened. Invoking command %u...\n",
           TA_CURRENTEL_CMD_READ);

    res = TEEC_InvokeCommand(&session, TA_CURRENTEL_CMD_READ,
                             &op, &origin);

    printf("TEEC_InvokeCommand result: 0x%x origin=0x%x\n",
           res, origin);

    TEEC_CloseSession(&session);
    TEEC_FinalizeContext(&ctx);

    return res == TEEC_SUCCESS ? 0 : 3;
}
