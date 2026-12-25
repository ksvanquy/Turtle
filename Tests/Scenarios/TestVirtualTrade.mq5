#property script_show_inputs

#include "..\TestSupport.mqh"

void OnStart()
{
   TurtleParams p;
   VirtualState v;
   MqlRates m1[];
   InitParams(p, SYSTEM_1);

   ZeroMemory(v);
   v.active = true; v.dir = 1; v.entry = 100.0; v.stop = 98.0;
   ArrayResize(m1, 2);
   SetRate(m1[0], 100.0, 100.1, 97.9, 98.0);
   SetRate(m1[1], 100.0, 100.1, 99.9, 100.0);
   bool skipAfterLoss = UpdateVirtualM1(v, p, 1, 1, 100.01, 90.0, 110.0, 1.0, m1);
   Check("TC110_virtual_loss_allows_next_breakout", !skipAfterLoss &&
         v.active && v.dir == 1 && v.hasHistory && !v.lastWin);

   ZeroMemory(v);
   v.active = true; v.dir = 1; v.entry = 100.0; v.stop = 98.0;
   SetRate(m1[0], 103.0, 103.5, 101.9, 102.5);
   SetRate(m1[1], 100.0, 100.1, 99.9, 100.0);
   bool skipAfterWin = UpdateVirtualM1(v, p, 1, 1, 100.01, 102.0, 110.0, 1.0, m1);
   Check("TC110_virtual_win_skips_next_breakout", skipAfterWin &&
         v.active && v.lastWin);

   ZeroMemory(v);
   v.active = true; v.dir = 1; v.entry = 100.0; v.stop = 98.0;
   Check("TC111_live_virtual_waits_before_exit",
         !UpdateVirtualTick(v, 110.0, 90.0, 99.0, 99.1) && v.active);
   Check("TC112_live_virtual_stop_records_loss",
         UpdateVirtualTick(v, 110.0, 90.0, 97.9, 98.0) &&
         !v.active && v.hasHistory && !v.lastWin && v.dir == 0);

   ZeroMemory(v);
   v.active = true; v.dir = -1; v.entry = 100.0; v.stop = 102.0;
   Check("TC113_live_virtual_channel_records_win",
         UpdateVirtualTick(v, 95.0, 90.0, 95.9, 96.0) &&
         !v.active && v.hasHistory && v.lastWin);

   PrintFormat("TestVirtualTrade: %d passed, %d failed", g_passed, g_failed);
}
