#property script_show_inputs

#include "..\TestSupport.mqh"

void OnStart()
{
   double highs[], lows[], closes[];
   InitPrimary(highs, lows, closes);
   highs[54] = 120.0;
   lows[54] = 80.0;
   highs[0] = 130.0;
   lows[0] = 70.0;
   highs[55] = 999.0;
   lows[55] = 1.0;

   CheckNear("TC002_Donchian20_excludes_current", HH(highs, 55, 20), 120.0);
   CheckNear("TC003_Exit10_low", LL(lows, 55, 10), 80.0);
   CheckNear("TC003_Exit10_high", HH(highs, 55, 10), 120.0);
   CheckNear("TC004_Donchian55_excludes_current", HH(highs, 55, 55), 130.0);
   CheckNear("TC004_Donchian55_low", LL(lows, 55, 55), 70.0);
   CheckNear("TC005_Donchian_mid", MID(highs, lows, 55, 20), 100.0);

   PrintFormat("TestDonchian: %d passed, %d failed", g_passed, g_failed);
}
