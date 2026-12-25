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
   s.dir = 1; s.units = 2; s.n = 1.0; s.lastFill = 101.0;
   s.stop[0] = 98.0; s.stop[1] = 99.5;
   SetOneRate(m1, 100.0, 100.10, 99.40, 99.60);
   TurtleStepM1(s, p, 55, 1.0, h, l, m1, b);
   Check("TC107_partial_stop", s.dir == 1 && s.units == 1 &&
         b.exitByStop && b.exitUnitsLeft == 1);
   CheckNear("TC107_stop_fill", b.exitPx, 99.5);

   ZeroMemory(s);
   s.dir = 1; s.units = 1; s.n = 1.0; s.stop[0] = 80.0;
   SetOneRate(m1, 100.0, 100.10, 89.90, 95.0);
   TurtleStepM1(s, p, 55, 1.0, h, l, m1, b);
   Check("TC108_long_exit_channel", s.dir == 0 && b.exitByChannel);
   CheckNear("TC108_channel_fill", b.exitPx, 89.99);

   InitParams(p, SYSTEM_2);
   p.allowSameBarReversal = true;
   ZeroMemory(s);
   s.dir = 1; s.units = 1; s.n = 1.0; s.stop[0] = 99.0;
   ArrayResize(m1, 2);
   SetRate(m1[0], 100.0, 100.10, 98.90, 99.50);
   SetRate(m1[1], 89.95, 89.98, 89.80, 89.90);
   TurtleStepM1(s, p, 55, 1.0, h, l, m1, b);
   Check("TC109_same_bar_reversal_enabled", s.dir == -1 && s.units == 1 &&
         b.entryDir == -1);

   p.allowSameBarReversal = false;
   ZeroMemory(s);
   s.dir = 1; s.units = 1; s.n = 1.0; s.stop[0] = 99.0;
   TurtleStepM1(s, p, 55, 1.0, h, l, m1, b);
   Check("TC109_same_bar_reversal_disabled", s.dir == 0 && b.entryDir == 0);

   PrintFormat("TestStop: %d passed, %d failed", g_passed, g_failed);
}
