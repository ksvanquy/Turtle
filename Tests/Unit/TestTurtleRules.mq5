#property script_show_inputs

#include "..\TestSupport.mqh"

void OnStart()
{
   Check("TC010_entry_lengths", TurtleEntryLen(SYSTEM_1) == 20 &&
         TurtleEntryLen(SYSTEM_2) == 55);
   Check("TC011_exit_lengths", TurtleExitLen(SYSTEM_1) == 10 &&
         TurtleExitLen(SYSTEM_2) == 20);
   Check("TC012_max_units", MAX_UNITS == 4);
   Check("TC013_failsafe_period", FAILSAFE == 55);

   PrintFormat("TestTurtleRules: %d passed, %d failed", g_passed, g_failed);
}
