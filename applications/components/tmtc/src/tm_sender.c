/**
 * @file    tm_sender.c
 * @author  Merlin Kooshmanian
 * @brief   Source file for TM_SENDER Task
 *
 * @copyright Copyright (c) TOLOSAT 2026
 * SPDX-License-Identifier: Apache-2.0
 */

/******************************* Include Files *******************************/

#include "tm_sender.h"
#include "kernel.h"
#include "pus.h"
#include "system_conf.h"

/***************************** Macros Definitions ****************************/

#define NB_SEND_ENTRY 6u /**< Maximum number of input queues */

/*************************** Functions Declarations **************************/

/*************************** Variables Definitions ***************************/

/*************************** Functions Definitions ***************************/

/**
 * @copydoc TmSenderMain
 */
void TmSenderMain(void)
{
    // Initialisation
    static pusTM_t IN_DMABUFF_SECTION send_tm          = { 0 };
    static pusSendTable_t tm_send_table[NB_SEND_ENTRY] = {
        { .queue = TM_PUS1 }, { .queue = TM_PUS3 }, { .queue = TM_PUS5 }, { .queue = TM_NORMAL }, { .queue = TM_PUS178 }, { .queue = TM_PUS193 },
    };
    static pusSendContext_t send_tm_context = {
        .send_table      = tm_send_table,
        .send_table_size = NB_SEND_ENTRY,
        .ref_tx          = PERIPH_UART1,
        .tx_type         = DEVICE_TYPE_PERIPHERAL,
        .tm              = &send_tm,
    };

    CheckError(InitTMSendContext(&send_tm_context), SEVERITY_MEDIUM);

    // Task Core
    while (1)
    {
        // Send TMs if any available
        CheckError(SendTM(&send_tm_context), SEVERITY_MEDIUM);

        CheckError(WaitSignal(SIGNAL_TM), SEVERITY_MEDIUM);
    }
}
