#include <stdint.h>
#include <tee_internal_api.h>
#include <tee_internal_api_extensions.h>
#include "currentel_ta.h"


TEE_Result TA_CreateEntryPoint(void)
{
    return TEE_SUCCESS;
}

void TA_DestroyEntryPoint(void)
{
}

TEE_Result TA_OpenSessionEntryPoint(uint32_t param_types,
                                    TEE_Param params[4],
                                    void **session_context)
{
    (void)param_types;
    (void)params;
    (void)session_context;

    return TEE_SUCCESS;
}

void TA_CloseSessionEntryPoint(void *session_context)
{
    (void)session_context;
}

TEE_Result TA_InvokeCommandEntryPoint(void *session_context,
                                      uint32_t command_id,
                                      uint32_t param_types,
                                      TEE_Param params[4])
{
    (void)session_context;
    (void)param_types;
    (void)params;

    if (command_id != TA_CURRENTEL_CMD_READ)
        return TEE_ERROR_NOT_SUPPORTED;

    /*
     * Intentionally attempt to read CurrentEL from user-mode TA (S-EL0).
     * The architectural outcome is not returned as a normal C value:
     * the instruction may raise an exception and terminate the TA.
     */
    uint64_t current_el;
    __asm__ volatile("mrs %0, CurrentEL" : "=r"(current_el));
    (void)current_el;

    return TEE_SUCCESS;
}
