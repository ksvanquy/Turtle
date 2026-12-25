#property script_show_inputs

#include "..\TestSupport.mqh"
#include <Turtle\Adapter\IndicatorRenderer.mqh>

void OnStart()
{
   Check("TC030_indicator_unit_code",
         TurtleIndicatorUnitCode(3, false) == "3U");
   Check("TC031_indicator_failsafe_unit_code",
         TurtleIndicatorUnitCode(1, true) == "FS55 1U");
   Check("TC032_indicator_stop_code",
         TurtleIndicatorStopCode(2) == "STOP 2N →2U");
   Check("TC033_indicator_flat_stop_code",
         TurtleIndicatorStopCode(0) == "STOP 2N");
   Check("TC034_indicator_long_color",
         TurtleIndicatorDirColor(1) == TURTLE_CLR_LONG);
   Check("TC035_indicator_short_color",
         TurtleIndicatorDirColor(-1) == TURTLE_CLR_SHORT);

   PrintFormat("TestIndicatorRenderer: %d passed, %d failed",
               g_passed, g_failed);
}
