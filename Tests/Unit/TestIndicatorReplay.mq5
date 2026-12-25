#property script_show_inputs

#include "..\TestSupport.mqh"
#include <Turtle\Adapter\IndicatorReplay.mqh>

void OnStart()
{
   datetime time[];
   ArrayResize(time, FAILSAFE + 2);
   datetime now = TimeCurrent();
   for(int i = 0; i < ArraySize(time); i++)
      time[i] = now - (ArraySize(time) - 1 - i) * 86400;

   TurtleParams params;
   InitParams(params, SYSTEM_2);
   params.executionMode = EXECUTION_MODE_PRESENT;
   TurtleIndicatorReplayContext present;
   TurtleReplayInitialize(present, params, time,
                          ArraySize(time), 55);
   Check("TC040_present_replay_context",
         !TurtleReplayIsHistorical(present) &&
         present.status == "Đang tải dữ liệu M1");

   params.executionMode = EXECUTION_MODE_HISTORICAL;
   TurtleIndicatorReplayContext historical;
   TurtleReplayInitialize(historical, params, time,
                          ArraySize(time), 55);
   Check("TC041_historical_replay_context",
         TurtleReplayIsHistorical(historical) &&
         historical.replayStartIndex == FAILSAFE &&
         historical.status == "HISTORICAL | PRIMARY_OHLC-only");

   PrintFormat("TestIndicatorReplay: %d passed, %d failed",
               g_passed, g_failed);
}
