#property script_show_inputs

#include <Turtle\Engine\TurtleEngine.mqh>
#include <Turtle\Risk\UnitSizing.mqh>

int g_passed = 0;
int g_failed = 0;

void Check(const string id, bool passed)
{
   if(passed)
   {
      g_passed++;
      Print("PASS ", id);
   }
   else
   {
      g_failed++;
      Print("FAIL ", id);
   }
}

void CheckNear(const string id, double actual, double expected, double tolerance = 1e-8)
{
   Check(id, MathAbs(actual - expected) <= tolerance);
   if(MathAbs(actual - expected) > tolerance)
      PrintFormat("  expected=%.8f actual=%.8f", expected, actual);
}

void InitParams(TurtleParams &p, ENUM_TURTLE system, bool strict = true)
{
   p.system = system;
   p.allowSameBarReversal = false;
   p.strictEntryBar = strict;
   p.tick = 0.01;
}

void InitPrimary(double &h[], double &l[], double &c[])
{
   ArrayResize(h, 56);
   ArrayResize(l, 56);
   ArrayResize(c, 56);
   for(int i = 0; i < 56; i++)
   {
      h[i] = 100.0;
      l[i] = 90.0;
      c[i] = 95.0;
   }
}

void SetRate(MqlRates &r, double open, double high, double low, double close)
{
   ZeroMemory(r);
   r.open = open;
   r.high = high;
   r.low = low;
   r.close = close;
}

void SetOneRate(MqlRates &m1[], double open, double high, double low, double close)
{
   ArrayResize(m1, 1);
   SetRate(m1[0], open, high, low, close);
}

void TestFormulaCases()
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

   CheckNear("TC005_unit_lots", TurtleUnitLotsFromSpec(2.0, 10000.0, 1.0,
             1.0, 0.01, 0.1, 0.01, 100.0), 0.5);
   CheckNear("TC006_tick_value_loss_used", TurtleUnitLotsFromSpec(2.0, 10000.0, 1.0,
             2.0, 0.01, 0.1, 0.01, 100.0), 0.2);
   CheckNear("TC006_tick_size_used", TurtleUnitLotsFromSpec(2.0, 10000.0, 1.0,
             1.0, 0.02, 0.1, 0.01, 100.0), 1.0);
   CheckNear("TC007_below_minimum", TurtleUnitLotsFromSpec(2.0, 10000.0, 1.0,
             1.0, 0.01, 0.1, 0.6, 100.0), 0.0);
   CheckNear("TC007_maximum_cap", TurtleUnitLotsFromSpec(0.1, 10000.0, 1.0,
             1.0, 0.01, 0.1, 0.01, 0.4), 0.4);

   double tv = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE_LOSS);
   double ts = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   double step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   double minLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double maxLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   double expected = TurtleUnitLotsFromSpec(2.0, 10000.0, 1.0,
                                             tv, ts, step, minLot, maxLot);
   CheckNear("TC008_symbol_tick_specs", TurtleUnitLots(_Symbol, 2.0, 10000.0, 1.0),
             expected);
}

void TestRuleCases()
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
}

void TestEdgeCases()
{
   double h[], l[], c[];
   MqlRates m1[];
   State s;
   TurtleParams p;
   TurtleBar b;
   InitPrimary(h, l, c);
   InitParams(p, SYSTEM_2);

   ZeroMemory(s);
   SetOneRate(m1, 101.0, 101.10, 100.90, 101.05);
   TurtleStepM1(s, p, 55, 1.0, h, l, m1, b);
   CheckNear("TC201_gap_entry_at_open", b.entryPx, 101.0);

   ZeroMemory(s);
   s.dir = 1; s.units = 1; s.n = 1.0; s.stop[0] = 99.0;
   SetOneRate(m1, 98.5, 99.2, 98.4, 98.7);
   TurtleStepM1(s, p, 55, 1.0, h, l, m1, b);
   Check("TC202_gap_stop_exits", s.dir == 0 && b.exitByStop);
   CheckNear("TC202_gap_fill_at_open", b.exitPx, 98.5);

   ZeroMemory(s);
   SetOneRate(m1, 100.0, 100.20, 97.50, 99.0);
   TurtleStepM1(s, p, 55, 1.0, h, l, m1, b);
   Check("TC203_entry_then_stop_same_M1", b.entryDir == 1 && s.dir == 0 &&
         b.exitByStop);
   CheckNear("TC203_stop_price", b.exitPx, 98.01);

   InitParams(p, SYSTEM_2, false);
   ZeroMemory(s);
   SetOneRate(m1, 100.0, 100.20, 97.50, 99.0);
   TurtleStepM1(s, p, 55, 1.0, h, l, m1, b);
   Check("TC203b_non_strict_uses_primary_close", b.entryDir == 1 && s.dir == 1);
   InitParams(p, SYSTEM_2);

   ZeroMemory(s);
   s.dir = 1; s.units = 1; s.n = 1.0; s.lastFill = 100.0; s.stop[0] = 99.0;
   SetOneRate(m1, 100.0, 100.60, 98.90, 100.0);
   TurtleStepM1(s, p, 55, 1.0, h, l, m1, b);
   Check("TC204_old_stop_before_add", s.dir == 0 && b.exitByStop && b.addDir == 0);

   ZeroMemory(s);
   s.dir = 1; s.units = 1; s.n = 1.0; s.lastFill = 100.0; s.stop[0] = 98.0;
   SetOneRate(m1, 100.0, 100.60, 98.40, 100.0);
   TurtleStepM1(s, p, 55, 1.0, h, l, m1, b);
   Check("TC204b_add_then_new_stop", s.dir == 0 && b.addDir == 1 &&
         b.exitByStop && b.exitUnitsLeft == 0);

   ZeroMemory(s);
   SetOneRate(m1, 95.0, 100.10, 89.90, 95.0);
   TurtleStepM1(s, p, 55, 1.0, h, l, m1, b);
   Check("TC205_dual_breakout_same_M1_is_skipped", b.entryDir == 0 && s.dir == 0);

   ArrayResize(m1, 2);
   SetRate(m1[0], 100.0, 100.5, 99.5, 100.2);
   SetRate(m1[1], 100.2, 101.0, 99.0, 100.5);
   Check("TC206_M1_OHLC_aggregation_matches",
         TurtleM1MatchesPrimaryBar(m1, 2, 100.0, 101.0, 99.0, 100.5, 0.001));
   Check("TC206_M1_OHLC_mismatch_rejected",
         !TurtleM1MatchesPrimaryBar(m1, 2, 100.0, 102.0, 99.0, 100.5, 0.001));
   Check("TC206_empty_M1_rejected",
         !TurtleM1MatchesPrimaryBar(m1, 0, 100.0, 101.0, 99.0, 100.5, 0.001));

   MqlRates emptyM1[];
   ArrayResize(emptyM1, 0);
   ZeroMemory(s);
   Check("TC207_empty_M1_does_not_step",
         !TurtleStepM1(s, p, 55, 1.0, h, l, emptyM1, b) &&
         s.dir == 0 && b.entryDir == 0);
}

void TestVirtualFilterCases()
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
}

void TestLiveVirtualTickCases()
{
   VirtualState v;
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
}

void OnStart()
{
   TestFormulaCases();
   TestRuleCases();
   TestEdgeCases();
   TestVirtualFilterCases();
   TestLiveVirtualTickCases();
   PrintFormat("TurtleCoreTests: %d passed, %d failed", g_passed, g_failed);
}
