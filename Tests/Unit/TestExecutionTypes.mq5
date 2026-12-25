#property script_show_inputs

#include "..\TestSupport.mqh"

void OnStart()
{
   ExecutionEvidence evidence;
   ExecutionEvidenceInitialize(evidence);
   Check("TC001_evidence_defaults_unavailable",
         evidence.status == UNAVAILABLE &&
         evidence.unavailableReason == EXECUTION_REASON_NONE);
   Check("TC002_evidence_status_text",
         ExecutionEvidenceStatusToString(VERIFIED) == "VERIFIED");
   Check("TC003_evidence_source_text",
         ExecutionEvidenceSourceToString(BROKER_FILL) == "BROKER_FILL");
   Check("TC004_policy_text",
         ExecutionPolicyToString(CONSERVATIVE_BACKTEST) ==
         "CONSERVATIVE_BACKTEST");
   Check("TC005_unavailable_reason_text",
         ExecutionUnavailableReasonToString(M1_PRIMARY_MISMATCH) ==
         "M1_PRIMARY_MISMATCH");
   Check("TC006_event_type_text",
         ExecutionEventTypeToString(EXECUTION_ENTRY) == "ENTRY");

   ExecutionResult result;
   ExecutionResultInitialize(result);
   Check("TC007_result_defaults",
         result.eventCount == 0 &&
         !result.stateChanged &&
         result.policy == VERIFIED_ONLY);

   Check("TC008_present_mode_is_default",
         EXECUTION_MODE_PRESENT == 0);
   Check("TC009_historical_mode_is_distinct",
         EXECUTION_MODE_HISTORICAL == 1 &&
         EXECUTION_MODE_HISTORICAL != EXECUTION_MODE_PRESENT);

   PrintFormat("TestExecutionTypes: %d passed, %d failed",
               g_passed, g_failed);
}
