/**
 * @file    tc_scheduler.c
 * @author  Merlin Kooshmanian
 * @brief   Source file for TC_SCHEDULER Task
 *
 * @copyright Copyright (c) TOLOSAT 2026
 * SPDX-License-Identifier: Apache-2.0
 */

/******************************* Include Files *******************************/

#include "tc_scheduler.h"
#include "kernel.h"
#include "pus.h"
#include "system_conf.h"

/***************************** Macros Definitions ****************************/

#define NB_PUS11_EXECUTION             4u /**< Number of pus11 execution functions */

#define NB_PUS11_PRIORITY_SUBSCHEDULES 2u /**< Number of pus11 schedules (low, high) priorities */
#define NB_PUS11_ROUTING_TABLE_ENTRIES 3u /**< Number of entries in the pus11 key routing table */

#define SCHED_ID_HIGH_PRIO             0u /**< Id of pus11 high priority subschedule */
#define SCHED_ID_LOW_PRIO              1u /**< Id of pus11 low priority subschedule */

/*************************** Functions Declarations **************************/

/*************************** Variables Definitions ***************************/

/*************************** Functions Definitions ***************************/

/**
 * @copydoc TcSchedulerMain
 */
void TcSchedulerMain(void)
{
    time_t next_tc_release_date = INVALID_TIME;

    /** Array of priority schedules each with their subschedule and data files */
    static pus11Schedule_t pus11_schedules[NB_PUS11_PRIORITY_SUBSCHEDULES] = {
        [SCHED_ID_HIGH_PRIO] = { .fil_schedule = PUS11_SCHED_HI_FILE, .fil_data = PUS11_DATA_HI_FILE },
        [SCHED_ID_LOW_PRIO]  = { .fil_schedule = PUS11_SCHED_LO_FILE, .fil_data = PUS11_DATA_LO_FILE },
    };

    /** Routing table with 3 entries to give priority routing: [ping (HI), enable HK (LO), disable HK (LO)] */
    static const pus11RoutingEntry_t pus11_routing_entries[NB_PUS11_ROUTING_TABLE_ENTRIES] = {
        { .key = BUILD_ROUTING_KEY(OBC_APID, 3u,  6u), .sched_id = SCHED_ID_LOW_PRIO  },
        { .key = BUILD_ROUTING_KEY(OBC_APID, 3u,  5u), .sched_id = SCHED_ID_LOW_PRIO  },
        { .key = BUILD_ROUTING_KEY(OBC_APID, 17u, 1u), .sched_id = SCHED_ID_HIGH_PRIO },
    };

    /** Routing table */
    static const pus11RoutingTable_t pus11_routing_table = {
        .size             = NB_PUS11_ROUTING_TABLE_ENTRIES,
        .entries          = pus11_routing_entries,
        .default_sched_id = SCHED_ID_LOW_PRIO,
    };

    static pus11Env_t pus11_env = {
        .pus11_status      = PUS11_ENABLE,
        .buffer_delayed_tc = TC_DELAYED,
        .nb_schedules      = NB_PUS11_PRIORITY_SUBSCHEDULES,
        .schedules         = pus11_schedules,
        .routing_table     = &pus11_routing_table,
    };

    static pusExecutionTableEntry_t sched_exec_entries[NB_PUS11_EXECUTION] = {
        { BUILD_ROUTING_KEY(OBC_APID, 11u, 1u), ExecuteS11SS1, TM_NOT_REQUESTED, &pus11_env },
        { BUILD_ROUTING_KEY(OBC_APID, 11u, 2u), ExecuteS11SS2, TM_NOT_REQUESTED, &pus11_env },
        { BUILD_ROUTING_KEY(OBC_APID, 11u, 3u), ExecuteS11SS3, TM_NOT_REQUESTED, &pus11_env },
        { BUILD_ROUTING_KEY(OBC_APID, 11u, 4u), ExecuteS11SS4, TM_NOT_REQUESTED, &pus11_env },
    };

    static pusExecutionContext_t sched_tc_context = {
        .execution_table =
        {
            .size    = NB_PUS11_EXECUTION,
            .entries = sched_exec_entries,
        },
        .buffer_tc  = TC_PUS11,
        .buffer_tm  = NO_BUFFER,
        .buffer_ack = TM_PUS1,
    };

    uint32_t kernel_clock_freq_hz = GetTickFreq();

    // Initialisation
    CheckError(InitS11(&pus11_env), SEVERITY_MEDIUM);
    CheckError(InitTCExecutionContext(&sched_tc_context), SEVERITY_MEDIUM);

    // Task Core
    while (1)
    {
        // Indicates whether the task must wait before processing the schedule again
        bool wait_for_signal = true;

        // Execute incoming TC
        CheckError(ExecuteTC(&sched_tc_context), SEVERITY_MEDIUM);

        // Process delayed TC
        CheckError(TryReleaseDelayedTC(&pus11_env, &next_tc_release_date), SEVERITY_MEDIUM);

        // If delayed TC is available
        if (next_tc_release_date != INVALID_TIME)
        {
            // Get current time
            time_t current_time = GetTime();

            // Set timer until next TC release date
            if (current_time < next_tc_release_date)
            {
                tick_t delay = CUC_TO_TICK(next_tc_release_date - current_time, kernel_clock_freq_hz);
                CheckError(SetTimer(PUS11_TIMER, delay, TIMER_ONESHOT), SEVERITY_MEDIUM);
                CheckError(StartTimer(PUS11_TIMER), SEVERITY_MEDIUM);
            }
            else
            {
                // Skip wait for signal (a delayed TC needs to be released)
                wait_for_signal = false;
            }
        }

        // Wait for timer end
        if (wait_for_signal)
        {
            CheckError(WaitSignal(SIGNAL_TIMER_ENDED | SIGNAL_TC), SEVERITY_MEDIUM);
        }
    }
}