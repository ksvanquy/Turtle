#ifndef TURTLE_ENGINE_M1_REPLAY_COMPATIBILITY_MQH
#define TURTLE_ENGINE_M1_REPLAY_COMPATIBILITY_MQH

#include <Turtle\Domain\TurtleRules.mqh>
#include <Turtle\Domain\TurtleState.mqh>
#include <Turtle\Engine\VirtualTrade.mqh>
#include <Turtle\Engine\PositionManager.mqh>
#include <Turtle\Indicators\Donchian.mqh>

// Compatibility only. Existing scenario tests call this primitive.
// Production adapters must use TurtleReplayM1Public.
bool TurtleStepM1(State &s, const TurtleParams &p, int i, double n,
                  const double &h[], const double &l[],
                  const MqlRates &m1[], TurtleBar &b)
{
   ZeroMemory(b);
   double enHi = HH(h, i, TurtleEntryLen(p.system));
   double enLo = LL(l, i, TurtleEntryLen(p.system));
   double exHi = HH(h, i, TurtleExitLen(p.system));
   double exLo = LL(l, i, TurtleExitLen(p.system));
   b.enHi = enHi;
   b.enLo = enLo;
   b.exHi = exHi;
   b.exLo = exLo;

   int count = ArraySize(m1);
   if(count <= 0) return false;

   int brk = 0;
   int brkIndex = -1;
   double brkPx = 0.0;
   bool breakoutAmbiguous = false;
   for(int k = 0; k < count; k++)
   {
      bool up = m1[k].high > enHi;
      bool dn = m1[k].low < enLo;
      if(up && dn)
      {
         breakoutAmbiguous = true;
         break;
      }
      if(up)
      {
         brk = 1;
         brkIndex = k;
         brkPx = MathMax(m1[k].open, enHi + p.tick);
         break;
      }
      if(dn)
      {
         brk = -1;
         brkIndex = k;
         brkPx = MathMin(m1[k].open, enLo - p.tick);
         break;
      }
   }

   bool skipS1 = false;
   if(p.system == SYSTEM_1)
      skipS1 = UpdateVirtualM1(
         s.virt, p, brk, brkIndex, brkPx,
         exHi, exLo, n, m1);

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

   for(int k = 0; k < count; k++)
   {
      if(s.dir != 0)
      {
         double channel = s.dir > 0 ? exLo : exHi;
         bool channelHit =
            s.dir > 0
            ? m1[k].low < channel
            : m1[k].high > channel;
         while(s.units > 0)
         {
            double stop = s.stop[s.units - 1];
            bool checkStop =
               !newFillThisBar ||
               p.strictEntryBar ||
               k == count - 1;
            bool stopHit = false;
            if(checkStop)
            {
               if(newFillThisBar && !p.strictEntryBar)
                  stopHit =
                     s.dir > 0
                     ? m1[k].close <= stop
                     : m1[k].close >= stop;
               else
                  stopHit =
                     s.dir > 0
                     ? m1[k].low <= stop
                     : m1[k].high >= stop;
            }
            if(!stopHit && !channelHit) break;

            bool byStop =
               stopHit &&
               (!channelHit || s.dir * (stop - channel) >= 0);
            double level =
               byStop
               ? stop
               : channel - s.dir * p.tick;
            double price =
               s.dir > 0
               ? MathMin(m1[k].open, level)
               : MathMax(m1[k].open, level);
            int direction = s.dir;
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
                  b.exit2Px = price;
                  b.exit2UnitsLeft = 0;
                  b.exit2ByChannel = true;
               }
               else
               {
                  b.exitByChannel = true;
                  b.exitDir = direction;
                  b.exitPx = price;
                  b.exitUnitsLeft = 0;
               }
               s.units = 0;
            }
            if(byStop &&
               !(exitedThisBar && b.entryDir != 0))
            {
               b.exitDir = direction;
               b.exitPx = price;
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

      if(entryAllowed &&
         !entryUsedThisBar &&
         s.dir == 0 &&
         (!exitedThisBar || p.allowSameBarReversal))
      {
         bool up = m1[k].high > entryHi;
         bool dn = m1[k].low < entryLo;
         if(up && dn) entryAllowed = false;
         int direction =
            up == dn ? 0 : (up ? 1 : -1);
         if(forcedEntryDir != 0 &&
            direction != forcedEntryDir)
            direction = 0;
         if(exitedThisBar &&
            direction == heldDir)
            direction = 0;

         if(direction != 0)
         {
            double price =
               direction > 0
               ? MathMax(m1[k].open, entryHi + p.tick)
               : MathMin(m1[k].open, entryLo - p.tick);
            s.dir = direction;
            s.units = 1;
            s.reduced = false;
            s.isFailsafe = entryFailsafe;
            s.n = n;
            s.lastFill = price;
            s.stop[0] =
               price - direction * 2.0 * s.n;
            b.entryDir = direction;
            b.entryPx = price;
            b.entryFailsafe = entryFailsafe;
            entryUsedThisBar = true;
            newFillThisBar = true;
         }
      }

      bool second = exitedThisBar && b.entryDir != 0;
      if(s.dir != 0 &&
         entryUsedThisBar &&
         (p.strictEntryBar || k == count - 1))
      {
         double test =
            p.strictEntryBar
            ? (s.dir > 0 ? m1[k].low : m1[k].high)
            : m1[k].close;
         while(s.units > 0 &&
               s.dir *
               (test - s.stop[s.units - 1]) <= 0)
            TurtleRecordStop(s, b, second);
      }

      while(s.dir != 0 &&
            !s.reduced &&
            s.units < MAX_UNITS)
      {
         double level =
            s.lastFill + s.dir * 0.5 * s.n;
         if(!(s.dir > 0
              ? m1[k].high >= level
              : m1[k].low <= level))
            break;
         double price =
            s.dir > 0
            ? MathMax(m1[k].open, level)
            : MathMin(m1[k].open, level);
         for(int j = 0; j < s.units; j++)
            s.stop[j] += s.dir * 0.5 * s.n;
         s.stop[s.units] =
            price - s.dir * 2.0 * s.n;
         s.lastFill = price;
         s.units++;
         newFillThisBar = true;
         b.addDir = s.dir;
         b.addPx = price;
         b.addUnits = s.units;

         if(p.strictEntryBar || k == count - 1)
         {
            double test =
               p.strictEntryBar
               ? (s.dir > 0 ? m1[k].low : m1[k].high)
               : m1[k].close;
            while(s.units > 0 &&
                  s.dir *
                  (test - s.stop[s.units - 1]) <= 0)
               TurtleRecordStop(s, b, second);
         }
      }
   }

   return true;
}

#endif
