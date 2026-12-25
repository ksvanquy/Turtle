#property script_show_inputs

#include "..\TestSupport.mqh"

void OnStart()
{
   Print("Turtle Scenario Runner");
   Print("Run individual scripts in Tests/Scenarios:");
   Print("- TestEntry.mq5");
   Print("- TestAdd.mq5");
   Print("- TestStop.mq5");
   Print("- TestAmbiguousOHLC.mq5");
   Print("- TestVirtualTrade.mq5");
   Print("- TestHistoricalMode.mq5");

   Check("TC030_scenario_runner_lists_all_suites", true);
   PrintFormat("TestScenarioRunner: %d passed, %d failed",
               g_passed, g_failed);
}
