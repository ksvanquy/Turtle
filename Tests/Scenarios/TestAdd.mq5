#property script_show_inputs

#include "..\TestSupport.mqh"

void OnStart()
{
   double h[], l[], c[];
   MqlRates m1[];
   State s;
   TurtleParams p;
   TurtleBar b;

   InitPrimary(h, l, c);
   InitParams(p, SYSTEM_2);
   ZeroMemory(s);
   ArrayResize(m1, 2);
   SetRate(m1[0], 100.0, 100.10, 99.90, 100.05);
   SetRate(m1[1], 100.20, 100.51, 100.20, 100.50);
   TurtleStepM1(s, p, 55, 1.0, h, l, m1, b);
   Check("TC105_add_one_unit", s.units == 2 && b.addUnits == 2);
   CheckNear("TC105_add_price", b.addPx, 100.51);
   CheckNear("TC105_stop_moved", s.stop[0], 98.51);

   ZeroMemory(s);
   SetRate(m1[1], 100.20, 101.60, 100.20, 101.50);
   TurtleStepM1(s, p, 55, 1.0, h, l, m1, b);
   Check("TC106_max_four_units", s.units == MAX_UNITS && b.addUnits == MAX_UNITS);

   PrintFormat("TestAdd: %d passed, %d failed", g_passed, g_failed);
}
