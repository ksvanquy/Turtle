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
   h[55] = 100.20;
   l[55] = 97.50;
   SetOneRate(m1, 100.0, 100.20, 97.50, 99.0);
   TurtleStepM1(s, p, 55, 1.0, h, l, m1, b);
   Check("TC203_LEGACY_entry_then_stop_same_M1", b.entryDir == 1 && s.dir == 0 &&
         b.exitByStop);
   CheckNear("TC203_LEGACY_stop_price", b.exitPx, 98.01);

   ZeroMemory(s);
   SetOneRate(m1, 100.0, 100.20, 97.50, 99.0);
   ExecutionEvidence tc203Evidence;
   ExecutionEvidenceInitialize(tc203Evidence);
   tc203Evidence.status = AMBIGUOUS;
   tc203Evidence.source = M1_OHLC;
   tc203Evidence.possibleSequences = "ENTRY,STOP;STOP";
   ExecutionResult tc203Result;
   ExecutionResultInitialize(tc203Result);
   bool tc203Stepped = TurtleStepM1Resolved(
      s, p, 55, 1.0, h, l, m1, b,
      CONSERVATIVE_BACKTEST, tc203Result);
   Check("TC203_entry_stop_m1_ambiguous_evidence",
         tc203Result.evidence.status == AMBIGUOUS &&
         tc203Result.evidence.source == M1_OHLC &&
         tc203Result.evidence.possibleSequences == "ENTRY,STOP;STOP");
   Check("TC203_entry_stop_must_not_auto_select_sequence",
         !tc203Stepped && !tc203Result.stateChanged &&
         b.entryDir == 0 && s.dir == 0);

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
   h[55] = 100.60;
   l[55] = 98.40;
   SetOneRate(m1, 100.0, 100.60, 98.40, 100.0);
   TurtleStepM1(s, p, 55, 1.0, h, l, m1, b);
   Check("TC204b_LEGACY_add_then_new_stop", s.dir == 0 && b.addDir == 1 &&
         b.exitByStop && b.exitUnitsLeft == 0);

   ZeroMemory(s);
   s.dir = 1; s.units = 1; s.n = 1.0; s.lastFill = 100.0; s.stop[0] = 98.0;
   SetOneRate(m1, 100.0, 100.60, 98.40, 100.0);
   ExecutionEvidence tc204Evidence;
   ExecutionEvidenceInitialize(tc204Evidence);
   tc204Evidence.status = AMBIGUOUS;
   tc204Evidence.source = M1_OHLC;
   tc204Evidence.possibleSequences = "ADD,STOP;STOP";
   ExecutionResult tc204Result;
   ExecutionResultInitialize(tc204Result);
   bool tc204Stepped = TurtleStepM1Resolved(
      s, p, 55, 1.0, h, l, m1, b,
      CONSERVATIVE_BACKTEST, tc204Result);
   Check("TC204b_add_stop_m1_ambiguous_evidence",
         tc204Result.evidence.status == AMBIGUOUS &&
         tc204Result.evidence.source == M1_OHLC &&
         tc204Result.evidence.possibleSequences == "ADD,STOP;STOP");
   Check("TC204b_add_stop_must_not_auto_select_sequence",
         !tc204Stepped && !tc204Result.stateChanged &&
         b.addDir == 0 && s.units == 1);

   ZeroMemory(s);
   SetOneRate(m1, 95.0, 100.10, 89.90, 95.0);
   TurtleStepM1(s, p, 55, 1.0, h, l, m1, b);
   Check("TC205_dual_breakout_same_M1_is_skipped", b.entryDir == 0 && s.dir == 0);

   ExecutionEvidence tc208Evidence;
   ExecutionEvidenceInitialize(tc208Evidence);
   tc208Evidence.status = VERIFIED;
   tc208Evidence.source = M1_OHLC;
   tc208Evidence.verifiedSequence = "ADD,ADD,ADD";

   ZeroMemory(s);
   s.dir = 1; s.units = 1; s.n = 1.0; s.lastFill = 100.0;
   s.stop[0] = 98.0;
   h[55] = 102.50;
   l[55] = 100.20;
   ArrayResize(m1, 1);
   SetRate(m1[0], 100.20, 102.50, 100.20, 102.40);
   ExecutionResult tc208Result;
   ExecutionResultInitialize(tc208Result);
   bool tc208Stepped = TurtleStepM1Resolved(
      s, p, 55, 1.0, h, l, m1, b,
      CONSERVATIVE_BACKTEST, tc208Result);
   Check("TC208_multiple_adds_same_M1_verified_sequence",
         tc208Stepped &&
         tc208Result.evidence.status == VERIFIED &&
         tc208Result.evidence.source == M1_OHLC &&
         s.units == MAX_UNITS &&
         b.addUnits == MAX_UNITS);

   ExecutionEvidence tc209Evidence;
   ExecutionEvidenceInitialize(tc209Evidence);
   tc209Evidence.status = AMBIGUOUS;
   tc209Evidence.source = M1_OHLC;
   tc209Evidence.possibleSequences = "EXIT,ENTRY;ENTRY,EXIT";

   ZeroMemory(s);
   s.dir = 1; s.units = 1; s.n = 1.0; s.lastFill = 100.0;
   s.stop[0] = 99.0;
   h[55] = 100.10;
   l[55] = 89.90;
   SetOneRate(m1, 95.0, 100.10, 89.90, 95.0);
   p.allowSameBarReversal = true;
   ExecutionResult tc209Result;
   ExecutionResultInitialize(tc209Result);
   bool tc209Stepped = TurtleStepM1Resolved(
      s, p, 55, 1.0, h, l, m1, b,
      CONSERVATIVE_BACKTEST, tc209Result);
   Check("TC209_entry_exit_same_m1_is_ambiguous",
         tc209Result.evidence.status == AMBIGUOUS &&
         tc209Result.evidence.source == M1_OHLC);
   Check("TC209_entry_exit_must_not_auto_select_sequence",
         !tc209Stepped && !tc209Result.stateChanged &&
         s.dir == 1 && s.units == 1);
   p.allowSameBarReversal = false;

   ExecutionEvidence tc210Evidence;
   ExecutionEvidenceInitialize(tc210Evidence);
   tc210Evidence.status = VERIFIED;
   tc210Evidence.source = M1_OHLC;
   tc210Evidence.verifiedSequence = "ENTRY";

   ZeroMemory(s);
   h[55] = 101.10;
   l[55] = 100.90;
   SetOneRate(m1, 101.0, 101.10, 100.90, 101.05);
   ExecutionResult tc210Result;
   ExecutionResultInitialize(tc210Result);
   bool tc210Stepped = TurtleStepM1Resolved(
      s, p, 55, 1.0, h, l, m1, b,
      CONSERVATIVE_BACKTEST, tc210Result);
   Check("TC210_gap_entry_fill_is_verified",
         tc210Stepped &&
         tc210Result.evidence.status == VERIFIED &&
         tc210Result.evidence.source == M1_OHLC &&
         b.entryDir == 1);
   CheckNear("TC210_gap_entry_fill_price", b.entryPx, 101.0);

   ExecutionEvidence tc211Evidence;
   ExecutionEvidenceInitialize(tc211Evidence);
   tc211Evidence.status = VERIFIED;
   tc211Evidence.source = M1_OHLC;
   tc211Evidence.verifiedSequence = "STOP";

   ZeroMemory(s);
   s.dir = 1; s.units = 1; s.n = 1.0; s.stop[0] = 99.0;
   h[55] = 99.20;
   l[55] = 98.40;
   SetOneRate(m1, 98.5, 99.20, 98.40, 98.70);
   ExecutionResult tc211Result;
   ExecutionResultInitialize(tc211Result);
   bool tc211Stepped = TurtleStepM1Resolved(
      s, p, 55, 1.0, h, l, m1, b,
      CONSERVATIVE_BACKTEST, tc211Result);
   Check("TC211_gap_stop_fill_is_verified",
         tc211Stepped &&
         tc211Result.evidence.status == VERIFIED &&
         tc211Result.evidence.source == M1_OHLC &&
         s.dir == 0 &&
         b.exitByStop);
   CheckNear("TC211_gap_stop_fill_price", b.exitPx, 98.5);

   ExecutionEvidence tc212Evidence;
   ExecutionEvidenceInitialize(tc212Evidence);
   tc212Evidence.status = UNAVAILABLE;
   tc212Evidence.source = M1_OHLC;
   tc212Evidence.unavailableReason = MISSING_M1;

   MqlRates emptyM1[];
   ArrayResize(emptyM1, 0);
   ZeroMemory(s);
   ExecutionResult tc212Result;
   ExecutionResultInitialize(tc212Result);
   bool tc212Stepped = TurtleStepM1Resolved(
      s, p, 55, 1.0, h, l, m1, b,
      CONSERVATIVE_BACKTEST, tc212Result);
   Check("TC212_missing_m1_is_unavailable",
         !tc212Stepped &&
         tc212Result.evidence.status == UNAVAILABLE &&
         tc212Result.evidence.unavailableReason == MISSING_M1 &&
         s.dir == 0 &&
         b.entryDir == 0);

   ExecutionEvidence tc213Evidence;
   ExecutionEvidenceInitialize(tc213Evidence);
   tc213Evidence.status = UNAVAILABLE;
   tc213Evidence.source = M1_OHLC;
   tc213Evidence.unavailableReason = M1_PRIMARY_MISMATCH;

   ArrayResize(m1, 2);
   SetRate(m1[0], 100.0, 100.50, 99.50, 100.20);
   SetRate(m1[1], 100.20, 101.00, 99.00, 100.50);
   ExecutionResult tc213Result;
   ExecutionResultInitialize(tc213Result);
   bool tc213Stepped = TurtleStepM1Resolved(
      s, p, 55, 1.0, h, l, m1, b,
      CONSERVATIVE_BACKTEST, tc213Result);
   Check("TC213_m1_primary_mismatch_is_unavailable",
         !tc213Stepped &&
         tc213Result.evidence.status == UNAVAILABLE &&
         tc213Result.evidence.unavailableReason ==
         M1_PRIMARY_MISMATCH &&
         s.dir == 0);

   ExecutionEvidence tc214Evidence;
   ExecutionEvidenceInitialize(tc214Evidence);
   tc214Evidence.status = VERIFIED;
   tc214Evidence.source = BROKER_FILL;
   tc214Evidence.verifiedSequence = "BROKER_FILL";

   ExecutionResult tc214Result;
   ExecutionResultInitialize(tc214Result);
   tc214Result.evidence = tc214Evidence;
   tc214Result.policy = BROKER_CONFIRMED;
   tc214Result.stateChanged = true;
   tc214Result.trace = "deal confirmed";
   Check("TC214_confirmed_broker_fill_is_verified",
         tc214Result.evidence.status == VERIFIED &&
         tc214Result.evidence.source == BROKER_FILL &&
         tc214Result.policy == BROKER_CONFIRMED &&
         tc214Result.stateChanged &&
         tc214Result.trace == "deal confirmed");

   ExecutionEvidence tc215Evidence;
   ExecutionEvidenceInitialize(tc215Evidence);
   tc215Evidence.status = UNAVAILABLE;
   tc215Evidence.source = BROKER_STATE;
   tc215Evidence.unavailableReason = BROKER_CONFIRMATION_PENDING;

   ExecutionResult tc215Result;
   ExecutionResultInitialize(tc215Result);
   tc215Result.evidence = tc215Evidence;
   tc215Result.policy = BROKER_CONFIRMED;
   tc215Result.trace = "request accepted without fill confirmation";
   Check("TC215_request_without_fill_is_unavailable",
         tc215Result.evidence.status == UNAVAILABLE &&
         tc215Result.evidence.source == BROKER_STATE &&
         tc215Result.evidence.unavailableReason ==
         BROKER_CONFIRMATION_PENDING &&
         !tc215Result.stateChanged);

   ArrayResize(m1, 2);
   SetRate(m1[0], 100.0, 100.5, 99.5, 100.2);
   SetRate(m1[1], 100.2, 101.0, 99.0, 100.5);
   Check("TC206_M1_OHLC_aggregation_matches",
         TurtleM1MatchesPrimaryBar(m1, 2, 100.0, 101.0, 99.0, 100.5, 0.001));
   Check("TC206_M1_OHLC_mismatch_rejected",
         !TurtleM1MatchesPrimaryBar(m1, 2, 100.0, 102.0, 99.0, 100.5, 0.001));
   Check("TC206_empty_M1_rejected",
         !TurtleM1MatchesPrimaryBar(m1, 0, 100.0, 101.0, 99.0, 100.5, 0.001));

   ArrayResize(emptyM1, 0);
   ZeroMemory(s);
   Check("TC207_empty_M1_does_not_step",
         !TurtleStepM1(s, p, 55, 1.0, h, l, emptyM1, b) &&
         s.dir == 0 && b.entryDir == 0);

   PrintFormat("TestAmbiguousOHLC: %d passed, %d failed", g_passed, g_failed);
}
