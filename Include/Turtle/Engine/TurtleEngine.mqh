#ifndef TURTLE_ENGINE_TURTLE_ENGINE_MQH
#define TURTLE_ENGINE_TURTLE_ENGINE_MQH

#include <Turtle\Domain\TurtleRules.mqh>
#include <Turtle\Domain\TurtleState.mqh>
#include <Turtle\Indicators\Donchian.mqh>
#include <Turtle\Indicators\TurtleN.mqh>
#include <Turtle\Engine\VirtualTrade.mqh>
#include <Turtle\Engine\PositionManager.mqh>
#include <Turtle\Domain\ExecutionTypes.mqh>
#include <Turtle\Engine\ExecutionResolver.mqh>

bool TurtleM1MatchesPrimaryBar(const MqlRates &m1[], int count,
                               double barOpen, double barHigh, double barLow, double barClose,
                               double tolerance)
{
   if(count <= 0) return false;
   double m1High = m1[0].high;
   double m1Low = m1[0].low;
   for(int k = 1; k < count; k++)
   {
      m1High = MathMax(m1High, m1[k].high);
      m1Low = MathMin(m1Low, m1[k].low);
   }

   return MathAbs(m1[0].open - barOpen) <= tolerance &&
          MathAbs(m1High - barHigh) <= tolerance &&
          MathAbs(m1Low - barLow) <= tolerance &&
          MathAbs(m1[count - 1].close - barClose) <= tolerance;
}

// HISTORICAL visualization path. OHLC-only output is intentionally not
// broker evidence and must not be reported as verified fill sequencing.
void TurtleStepHistoricalOHLCOnly(State &s, const TurtleParams &p, int i, double n,
                                  const double &o[], const double &h[],
                                  const double &l[], const double &c[],
                                  TurtleBar &b)
{
   ZeroMemory(b);
   double enHi = HH(h, i, TurtleEntryLen(p.system)), enLo = LL(l, i, TurtleEntryLen(p.system));
   double exHi = HH(h, i, TurtleExitLen(p.system)),  exLo = LL(l, i, TurtleExitLen(p.system));
   b.enHi = enHi; b.enLo = enLo; b.exHi = exHi; b.exLo = exLo;

   bool up = h[i] > enHi, dn = l[i] < enLo;
   if(up && dn) { up = (enHi - o[i] <= o[i] - enLo); dn = !up; }
   int    brk   = up ? 1 : (dn ? -1 : 0);
   double brkPx = up ? MathMax(o[i], enHi + p.tick) : MathMin(o[i], enLo - p.tick);

   bool skipS1 = false;
   if(p.system == SYSTEM_1)
      skipS1 = UpdateVirtual(s.virt, p, brk, brkPx, exHi, exLo, n, o[i], h[i], l[i]);

   // 1. Thoát vị thế đang giữ
   bool exitedThisBar = false;
   int  heldDir = s.dir;
   if(s.dir != 0)
   {
      double ch    = s.dir > 0 ? exLo : exHi;
      bool   chHit = s.dir > 0 ? l[i] < ch : h[i] > ch;   // vượt kênh, chạm chưa tính
      while(s.units > 0)
      {
         double sp = s.stop[s.units - 1];
         bool stopHit = s.dir > 0 ? l[i] <= sp : h[i] >= sp;
         if(!stopHit && !chHit) break;
         bool byStop = stopHit && (!chHit || s.dir * (sp - ch) >= 0);
         double lv = byStop ? sp : ch - s.dir * p.tick;
         b.exitDir = s.dir;
         b.exitPx  = s.dir > 0 ? MathMin(o[i], lv) : MathMax(o[i], lv);

         if(byStop) { s.units--; s.reduced = true; b.exitByStop = true; }
         else       { s.units = 0; b.exitByChannel = true; }
      }
      b.exitUnitsLeft = s.units;
      if(s.units == 0) { s.dir = 0; s.isFailsafe = false; exitedThisBar = true; }
   }

   // 2. Vào lệnh
   if(s.dir == 0 && (!exitedThisBar || p.allowSameBarReversal))
   {
      int    d  = 0;
      double px = 0;
      bool   fs = false;

      if(p.system == SYSTEM_1)
      {
         if(brk != 0 && !skipS1)
         {
            d = brk; px = brkPx;
         }
         else if(brk != 0 && skipS1)
         {
            double fh = HH(h, i, FAILSAFE), fl = LL(l, i, FAILSAFE);
            if(brk > 0 && h[i] > fh)      { d = 1;  px = MathMax(o[i], fh + p.tick); fs = true; }
            else if(brk < 0 && l[i] < fl) { d = -1; px = MathMin(o[i], fl - p.tick); fs = true; }
         }
      }
      else
      {
         if(brk != 0) { d = brk; px = brkPx; }
      }

      if(exitedThisBar && d == heldDir) d = 0;   // nến thoát chỉ được đảo chiều

      if(d != 0)
      {
         s.dir = d; s.units = 1; s.reduced = false; s.isFailsafe = fs;
         s.n = n; s.lastFill = px; s.stop[0] = px - d * 2 * s.n;
         b.entryDir = d; b.entryPx = px; b.entryFailsafe = fs;
      }
   }

   // 3. Nhồi mỗi 0.5N
   while(s.dir != 0 && !s.reduced && s.units < MAX_UNITS)
   {
      double lv = s.lastFill + s.dir * 0.5 * s.n;
      if(!(s.dir > 0 ? h[i] >= lv : l[i] <= lv)) break;
      double px = s.dir > 0 ? MathMax(o[i], lv) : MathMin(o[i], lv);
      for(int k = 0; k < s.units; k++)
         s.stop[k] += s.dir * 0.5 * s.n;
      s.stop[s.units] = px - s.dir * 2 * s.n;
      s.lastFill = px;
      s.units++;
      b.addDir = s.dir; b.addPx = px; b.addUnits = s.units;
   }

   // 4. Stop sau khi khớp mới (hoặc giá đóng vượt stop)
   // Lệnh mới sau đảo chiều bị stop ngay: tách riêng, không ghi đè lần thoát của lệnh cũ
   bool second  = (exitedThisBar && b.entryDir != 0);
   bool newFill = (b.entryDir != 0 || b.addDir != 0);
   while(s.dir != 0)
   {
      // Giá kiểm tra stop: râu bất lợi (nến có khớp mới) hoặc giá đóng
      double test = c[i];
      if(p.strictEntryBar && newFill) test = s.dir > 0 ? l[i] : h[i];
      if(s.dir * (test - s.stop[s.units - 1]) > 0) break;

      int    d  = s.dir;
      double px = s.stop[s.units - 1];
      s.units--;
      s.reduced = true;
      if(s.units == 0) { s.dir = 0; s.isFailsafe = false; }

      if(second)
      {
         b.exit2Dir = d; b.exit2Px = px; b.exit2UnitsLeft = s.units;
      }
      else
      {
         b.exitDir = d; b.exitPx = px; b.exitUnitsLeft = s.units;
         b.exitByStop = true; b.exitByChannel = false;
      }
   }
}

// Compatibility replay primitive: processes M1 bars directly but does not
// itself expose evidence/policy. Production callers must use
// TurtleStepM1Resolved and must not treat its fill as broker-confirmed.
bool TurtleStepM1(State &s, const TurtleParams &p, int i, double n,
                  const double &h[], const double &l[], const MqlRates &m1[], TurtleBar &b)
{
   ZeroMemory(b);
   double enHi = HH(h, i, TurtleEntryLen(p.system));
   double enLo = LL(l, i, TurtleEntryLen(p.system));
   double exHi = HH(h, i, TurtleExitLen(p.system));
   double exLo = LL(l, i, TurtleExitLen(p.system));
   b.enHi = enHi; b.enLo = enLo; b.exHi = exHi; b.exLo = exLo;

   int m1Count = ArraySize(m1);
   if(m1Count <= 0) return false;

   int brk = 0;
   int brkIndex = -1;
   double brkPx = 0;
   bool breakoutAmbiguous = false;
   for(int k = 0; k < m1Count; k++)
   {
      bool up = m1[k].high > enHi;
      bool dn = m1[k].low < enLo;
      if(up && dn) { breakoutAmbiguous = true; break; }
      if(up) { brk = 1; brkIndex = k; brkPx = MathMax(m1[k].open, enHi + p.tick); break; }
      if(dn) { brk = -1; brkIndex = k; brkPx = MathMin(m1[k].open, enLo - p.tick); break; }
   }

   bool skipS1 = false;
   if(p.system == SYSTEM_1)
      skipS1 = UpdateVirtualM1(s.virt, p, brk, brkIndex, brkPx, exHi, exLo, n, m1);

   double entryHi = enHi;
   double entryLo = enLo;
   bool entryFailsafe = false;
   bool entryAllowed = !breakoutAmbiguous;
   int forcedEntryDir = 0;
   if(p.system == SYSTEM_1 && skipS1)
   {
      entryAllowed = entryAllowed && brk != 0;
      if(entryAllowed)
      {
         entryHi = HH(h, i, FAILSAFE);
         entryLo = LL(l, i, FAILSAFE);
         entryFailsafe = true;
         forcedEntryDir = brk;
      }
   }

   bool exitedThisBar = false;
   bool entryUsedThisBar = false;
   bool newFillThisBar = false;
   int heldDir = s.dir;

   for(int k = 0; k < m1Count; k++)
   {
      if(s.dir != 0)
      {
         double ch = s.dir > 0 ? exLo : exHi;
         bool chHit = s.dir > 0 ? m1[k].low < ch : m1[k].high > ch;
         while(s.units > 0)
         {
            double sp = s.stop[s.units - 1];
            bool checkStop = !newFillThisBar || p.strictEntryBar || k == m1Count - 1;
            bool stopHit = false;
            if(checkStop)
            {
               if(newFillThisBar && !p.strictEntryBar)
                  stopHit = s.dir > 0 ? m1[k].close <= sp : m1[k].close >= sp;
               else
                  stopHit = s.dir > 0 ? m1[k].low <= sp : m1[k].high >= sp;
            }
            if(!stopHit && !chHit) break;

            bool byStop = stopHit && (!chHit || s.dir * (sp - ch) >= 0);
            double lv = byStop ? sp : ch - s.dir * p.tick;
            double px = s.dir > 0 ? MathMin(m1[k].open, lv) : MathMax(m1[k].open, lv);
            int d = s.dir;
            if(byStop)
            {
               if(exitedThisBar && b.entryDir != 0)
                  TurtleRecordStop(s, b, true);
               else
               {
                  b.exitByStop = true;
                  s.units--;
                  s.reduced = true;
               }
            }
            else
            {
               if(exitedThisBar && b.entryDir != 0)
               {
                  b.exit2Dir = s.dir;
                  b.exit2Px = px;
                  b.exit2UnitsLeft = 0;
                  b.exit2ByChannel = true;
               }
               else
               {
                  b.exitByChannel = true;
                  b.exitDir = d;
                  b.exitPx = px;
                  b.exitUnitsLeft = 0;
               }
               s.units = 0;
            }
            if(byStop && !(exitedThisBar && b.entryDir != 0))
            {
               b.exitDir = d;
               b.exitPx = px;
               b.exitUnitsLeft = s.units;
            }
         }
         if(s.units == 0)
         {
            s.dir = 0;
            s.isFailsafe = false;
            exitedThisBar = true;
         }
      }

      if(entryAllowed && !entryUsedThisBar && s.dir == 0 &&
         (!exitedThisBar || p.allowSameBarReversal))
      {
         bool up = m1[k].high > entryHi;
         bool dn = m1[k].low < entryLo;
         if(up && dn) entryAllowed = false;
         int d = up == dn ? 0 : (up ? 1 : -1);
         if(forcedEntryDir != 0 && d != forcedEntryDir) d = 0;
         if(exitedThisBar && d == heldDir) d = 0;

         if(d != 0)
         {
            double px = d > 0 ? MathMax(m1[k].open, entryHi + p.tick)
                              : MathMin(m1[k].open, entryLo - p.tick);
            s.dir = d;
            s.units = 1;
            s.reduced = false;
            s.isFailsafe = entryFailsafe;
            s.n = n;
            s.lastFill = px;
            s.stop[0] = px - d * 2.0 * s.n;
            b.entryDir = d;
            b.entryPx = px;
            b.entryFailsafe = entryFailsafe;
            entryUsedThisBar = true;
            newFillThisBar = true;
         }
      }

      bool second = (exitedThisBar && b.entryDir != 0);
      if(s.dir != 0 && entryUsedThisBar &&
         (p.strictEntryBar || k == m1Count - 1))
      {
         double test = p.strictEntryBar ? (s.dir > 0 ? m1[k].low : m1[k].high) : m1[k].close;
         while(s.units > 0 && s.dir * (test - s.stop[s.units - 1]) <= 0)
            TurtleRecordStop(s, b, second);
      }

      while(s.dir != 0 && !s.reduced && s.units < MAX_UNITS)
      {
         double lv = s.lastFill + s.dir * 0.5 * s.n;
         if(!(s.dir > 0 ? m1[k].high >= lv : m1[k].low <= lv)) break;
         double px = s.dir > 0 ? MathMax(m1[k].open, lv) : MathMin(m1[k].open, lv);
         for(int j = 0; j < s.units; j++)
            s.stop[j] += s.dir * 0.5 * s.n;
         s.stop[s.units] = px - s.dir * 2.0 * s.n;
         s.lastFill = px;
         s.units++;
         newFillThisBar = true;
         b.addDir = s.dir;
         b.addPx = px;
         b.addUnits = s.units;

         if(p.strictEntryBar || k == m1Count - 1)
         {
            double test = p.strictEntryBar ? (s.dir > 0 ? m1[k].low : m1[k].high) : m1[k].close;
            while(s.units > 0 && s.dir * (test - s.stop[s.units - 1]) <= 0)
               TurtleRecordStop(s, b, second);
         }
      }
   }

   return true;
}

void TurtleExecutionSnapshotCapture(const State &state,
                                    ExecutionStateSnapshot &snapshot)
{
   snapshot.dir = state.dir;
   snapshot.units = state.units;
   snapshot.reduced = state.reduced;
   snapshot.isFailsafe = state.isFailsafe;
   snapshot.n = state.n;
   snapshot.lastFill = state.lastFill;
   for(int i = 0; i < MAX_UNITS; i++)
      snapshot.stop[i] = state.stop[i];
}

bool TurtleExecutionStateChanged(const ExecutionStateSnapshot &before,
                                 const ExecutionStateSnapshot &after)
{
   if(before.dir != after.dir ||
      before.units != after.units ||
      before.reduced != after.reduced ||
      before.isFailsafe != after.isFailsafe ||
      before.n != after.n ||
      before.lastFill != after.lastFill)
      return true;

   for(int i = 0; i < MAX_UNITS; i++)
   {
      if(before.stop[i] != after.stop[i])
         return true;
   }
   return false;
}

void TurtleExecutionAppendEvent(ExecutionResult &result,
                                ENUM_EXECUTION_EVENT_TYPE type,
                                int direction,
                                int unitIndex,
                                double level,
                                double fillPrice,
                                datetime timestamp,
                                const ExecutionStateSnapshot &before,
                                const ExecutionStateSnapshot &after)
{
   if(result.eventCount >= MAX_EXECUTION_EVENTS)
      return;

   ExecutionEvent event;
   ZeroMemory(event);
   event.type = type;
   event.direction = direction;
   event.unitIndex = unitIndex;
   event.level = level;
   event.fillPrice = fillPrice;
   event.timestamp = timestamp;
   event.evidence = result.evidence;
   event.policy = result.policy;
   event.stateBefore = before;
   event.stateAfter = after;
   result.events[result.eventCount] = event;
   result.eventCount++;
}

// Applies the resolved M1 result to TurtleEngine while preserving
// TurtleStepM1 for legacy callers and tests.
bool TurtleStepM1Resolved(State &s, const TurtleParams &p, int i, double n,
                          const double &h[], const double &l[],
                          const MqlRates &m1[], TurtleBar &b,
                          ENUM_EXECUTION_POLICY policy,
                          ExecutionResult &result)
{
   ZeroMemory(b);
   if(!TurtleResolveM1(s, p, i, n, h, l, m1, policy, result))
      return false;

   ExecutionStateSnapshot before;
   ExecutionStateSnapshot after;
   TurtleExecutionSnapshotCapture(s, before);

   bool stepped = TurtleStepM1(s, p, i, n, h, l, m1, b);
   if(!stepped)
      return false;

   TurtleExecutionSnapshotCapture(s, after);
   datetime timestamp = result.evidence.sourceTo;

   if(b.entryDir != 0)
   {
      TurtleExecutionAppendEvent(result, EXECUTION_ENTRY, b.entryDir, 1,
                                 b.entryPx, b.entryPx, timestamp,
                                 before, after);
   }
   if(b.addDir != 0)
   {
      TurtleExecutionAppendEvent(result, EXECUTION_ADD, b.addDir,
                                 b.addUnits, b.addPx, b.addPx, timestamp,
                                 before, after);
   }
   if(b.exitByStop)
   {
      TurtleExecutionAppendEvent(result, EXECUTION_STOP, b.exitDir,
                                 b.exitUnitsLeft, b.exitPx, b.exitPx, timestamp,
                                 before, after);
   }
   if(b.exitByChannel)
   {
      TurtleExecutionAppendEvent(result, EXECUTION_EXIT, b.exitDir,
                                 b.exitUnitsLeft, b.exitPx, b.exitPx, timestamp,
                                 before, after);
   }
   if(b.exit2Dir != 0)
   {
      TurtleExecutionAppendEvent(result, EXECUTION_STOP, b.exit2Dir,
                                 b.exit2UnitsLeft, b.exit2Px, b.exit2Px,
                                 timestamp, before, after);
   }

   result.stateChanged =
      TurtleExecutionStateChanged(before, after);
   result.trace = StringFormat(
      "TurtleEngine applied %s evidence with %s policy; events=%d",
      ExecutionEvidenceStatusToString(result.evidence.status),
      ExecutionPolicyToString(result.policy),
      result.eventCount);
   return true;
}

#endif
