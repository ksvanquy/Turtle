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
   SetOneRate(m1, 100.0, 100.10, 99.90, 100.05);
   Check("TC101_system2_long_step", TurtleStepM1(s, p, 55, 1.0, h, l, m1, b));
   Check("TC101_system2_long_entry", b.entryDir == 1 && s.dir == 1 && s.units == 1);
   CheckNear("TC101_entry_price", b.entryPx, 100.01);

   ZeroMemory(s);
   SetOneRate(m1, 89.95, 89.98, 89.80, 89.90);
   Check("TC102_system2_short_step", TurtleStepM1(s, p, 55, 1.0, h, l, m1, b));
   Check("TC102_system2_short_entry", b.entryDir == -1 && s.dir == -1 && s.units == 1);
   CheckNear("TC102_entry_price", b.entryPx, 89.95);

   InitPrimary(h, l, c);
   h[0] = 105.0;
   InitParams(p, SYSTEM_1);
   ZeroMemory(s);
   s.virt.hasHistory = true;
   s.virt.lastWin = false;
   SetOneRate(m1, 100.0, 100.10, 99.90, 100.05);
   TurtleStepM1(s, p, 55, 1.0, h, l, m1, b);
   Check("TC103_system1_loss_allows_next_20D", b.entryDir == 1 && !b.entryFailsafe);

   ZeroMemory(s);
   s.virt.hasHistory = true;
   s.virt.lastWin = true;
   SetOneRate(m1, 100.0, 100.10, 99.90, 100.05);
   TurtleStepM1(s, p, 55, 1.0, h, l, m1, b);
   Check("TC104_system1_win_skips_20D", b.entryDir == 0 && s.dir == 0);

   ZeroMemory(s);
   s.virt.hasHistory = true;
   s.virt.lastWin = true;
   ArrayResize(m1, 2);
   SetRate(m1[0], 100.0, 100.10, 99.90, 100.05);
   SetRate(m1[1], 104.50, 105.10, 104.40, 105.00);
   TurtleStepM1(s, p, 55, 1.0, h, l, m1, b);
   Check("TC104b_FS55_exception", b.entryDir == 1 && b.entryFailsafe);
   CheckNear("TC104b_FS55_entry_price", b.entryPx, 105.01);

   PrintFormat("TestEntry: %d passed, %d failed", g_passed, g_failed);
}
