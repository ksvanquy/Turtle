#property script_show_inputs

#include "..\TestSupport.mqh"

void OnStart()
{
   double h[], l[], c[];
   ArrayResize(h, 22);
   ArrayResize(l, 22);
   ArrayResize(c, 22);
   for(int i = 0; i < 22; i++)
   {
      h[i] = 2.0;
      l[i] = 1.0;
      c[i] = 1.5;
   }

   Check("TC001_insufficient_history", TurtleN(19, 0, h, l, c) == EMPTY_VALUE);
   double n20 = TurtleN(20, 0, h, l, c);
   CheckNear("TC001_initial_N", n20, 1.0);
   c[0] = 0.0;
   CheckNear("TC001_gap_in_true_range", TurtleN(20, 0, h, l, c), 1.05);
   c[0] = 1.5;
   h[21] = 4.0;
   CheckNear("TC001_Wilder_update", TurtleN(21, n20, h, l, c), 1.1);

   PrintFormat("TestTurtleN: %d passed, %d failed", g_passed, g_failed);
}
