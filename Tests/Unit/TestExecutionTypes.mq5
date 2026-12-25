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

   ExecutionStateSnapshot snapshotBefore;
   ExecutionStateSnapshot snapshotAfter;
   ZeroMemory(snapshotBefore);
   ZeroMemory(snapshotAfter);
   snapshotBefore.dir = 1;
   snapshotBefore.units = 1;
   snapshotAfter.dir = 1;
   snapshotAfter.units = 2;
   Check("TC010_public_broker_state_change",
         TurtleExecutionStateChanged(snapshotBefore, snapshotAfter));

   Check("TC011_evidence_status_policy_sources_valid",
         ExecutionEvidenceStatusIsValid(VERIFIED) &&
         ExecutionEvidenceStatusIsValid(AMBIGUOUS) &&
         ExecutionEvidenceStatusIsValid(UNAVAILABLE) &&
         ExecutionPolicyIsValid(VERIFIED_ONLY) &&
         ExecutionPolicyIsValid(CONSERVATIVE_BACKTEST) &&
         ExecutionPolicyIsValid(BROKER_CONFIRMED) &&
         ExecutionEvidenceSourceIsValid(PRIMARY_OHLC) &&
         ExecutionEvidenceSourceIsValid(M1_OHLC) &&
         ExecutionEvidenceSourceIsValid(TICK_HISTORY) &&
         ExecutionEvidenceSourceIsValid(LIVE_QUOTE) &&
         ExecutionEvidenceSourceIsValid(BROKER_FILL) &&
         ExecutionEvidenceSourceIsValid(BROKER_STATE));

   ExecutionEvidence verifiedEvidence;
   ExecutionEvidenceInitialize(verifiedEvidence);
   verifiedEvidence.status = VERIFIED;
   verifiedEvidence.source = BROKER_FILL;
   verifiedEvidence.unavailableReason = EXECUTION_REASON_NONE;
   Check("TC012_verified_evidence_valid",
         ExecutionEvidenceIsValid(verifiedEvidence));

   ExecutionEvidence unavailableEvidence;
   ExecutionEvidenceInitialize(unavailableEvidence);
   unavailableEvidence.status = UNAVAILABLE;
   unavailableEvidence.source = M1_OHLC;
   unavailableEvidence.unavailableReason = M1_DISCONTINUITY;
   Check("TC013_unavailable_evidence_valid",
         ExecutionEvidenceIsValid(unavailableEvidence));

   ExecutionEvidence invalidEvidence = unavailableEvidence;
   invalidEvidence.status = UNAVAILABLE;
   invalidEvidence.unavailableReason = EXECUTION_REASON_NONE;
   Check("TC014_unavailable_reason_required",
         !ExecutionEvidenceIsValid(invalidEvidence));

   ExecutionResult validResult;
   ExecutionResultInitialize(validResult);
   validResult.evidence = verifiedEvidence;
   validResult.policy = BROKER_CONFIRMED;
   validResult.stateChanged = false;
   Check("TC015_verified_result_valid",
         ExecutionResultIsValid(validResult));

   ExecutionResult invalidResult = validResult;
   invalidResult.stateChanged = true;
   invalidResult.eventCount = 0;
   Check("TC016_state_change_requires_event",
         !ExecutionResultIsValid(invalidResult));

   PrintFormat("TestExecutionTypes: %d passed, %d failed",
               g_passed, g_failed);
}
