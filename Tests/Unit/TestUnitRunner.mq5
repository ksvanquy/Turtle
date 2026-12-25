#property script_show_inputs

#include "..\TestSupport.mqh"

void OnStart()
{
   Print("Turtle Unit Runner");
   Print("Run individual scripts in Tests/Unit:");
   Print("- TestTurtleN.mq5");
   Print("- TestDonchian.mq5");
   Print("- TestUnitSizing.mq5");
   Print("- TestTurtleRules.mq5");
   Print("- TestExecutionTypes.mq5");
   Print("- TestIndicatorRenderer.mq5");
   Print("- TestIndicatorReplay.mq5");
   Print("- TestBrokerReconcile.mq5");
   Print("- TestTurtleState.mq5");
   Print("- TestStatePersistence.mq5");

   Check("TC025_unit_runner_lists_all_unit_suites",
         true);
   PrintFormat("TestUnitRunner: %d passed, %d failed",
               g_passed, g_failed);
}
