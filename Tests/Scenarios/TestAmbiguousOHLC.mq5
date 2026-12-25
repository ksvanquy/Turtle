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

   PrintFormat("TestAmbiguousOHLC: %d passed, %d failed", g_passed, g_failed);
}
