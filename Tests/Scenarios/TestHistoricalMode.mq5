#property script_show_inputs

#include "..\TestSupport.mqh"

void OnStart()
{
   double h[], l[], c[], o[];
   InitPrimary(h, l, c);
   ArrayResize(o, 56);
   for(int i = 0; i < 56; i++)
      o[i] = 95.0;

   State state;
   TurtleParams params;
   TurtleBar bar;
   ExecutionResult result;
   InitParams(params, SYSTEM_2);
   params.executionMode = EXECUTION_MODE_HISTORICAL;
   ZeroMemory(state);

   h[55] = 105.0;
   l[55] = 85.0;
   c[55] = 95.0;
   Check("TC216_historical_replay_public_result",
         TurtleReplayHistoricalPublic(
            state, params, 55, 1.0, o, h, l, c, bar, result));
   Check("TC217_historical_result_is_ambiguous",
         result.evidence.status == AMBIGUOUS &&
         result.evidence.source == PRIMARY_OHLC &&
         result.policy == CONSERVATIVE_BACKTEST &&
         StringFind(result.trace, "HISTORICAL") >= 0);

   ExecutionResult invalidResult = result;
   invalidResult.eventCount = -1;
   Check("TC218_historical_public_result_shape",
         ExecutionResultIsValid(result) &&
         !ExecutionResultIsValid(invalidResult));

   PrintFormat("TestHistoricalMode: %d passed, %d failed",
               g_passed, g_failed);
}
