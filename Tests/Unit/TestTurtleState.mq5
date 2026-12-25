#property script_show_inputs

#include "..\TestSupport.mqh"
#include <Turtle\Domain\TurtleState.mqh>

void OnStart()
{
   State state;
   ZeroMemory(state);
   Check("TC017_flat_state_defaults",
         state.dir == 0 &&
         state.units == 0 &&
         !state.reduced &&
         !state.isFailsafe &&
         state.n == 0.0 &&
         state.lastFill == 0.0);

   VirtualState virtualState;
   ZeroMemory(virtualState);
   Check("TC018_virtual_state_defaults",
         !virtualState.active &&
         virtualState.dir == 0 &&
         !virtualState.lastWin &&
         !virtualState.hasHistory);

   TurtleBar bar;
   ZeroMemory(bar);
   Check("TC019_bar_defaults",
         bar.entryDir == 0 &&
         bar.addDir == 0 &&
         bar.exitDir == 0 &&
         bar.exit2Dir == 0 &&
         !bar.exitByStop &&
         !bar.exitByChannel &&
         !bar.exit2ByChannel);

   PrintFormat("TestTurtleState: %d passed, %d failed",
               g_passed, g_failed);
}
