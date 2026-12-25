#ifndef TURTLE_ENGINE_HISTORICAL_REPLAY_MQH
#define TURTLE_ENGINE_HISTORICAL_REPLAY_MQH

#include <Turtle\Domain\TurtleRules.mqh>
#include <Turtle\Domain\TurtleState.mqh>
#include <Turtle\Engine\VirtualTrade.mqh>
#include <Turtle\Domain\ExecutionTypes.mqh>
#include <Turtle\Indicators\Donchian.mqh>

// HISTORICAL visualization only. OHLC cannot verify fill sequencing.
void TurtleHistoricalReplayStep(State &s, const TurtleParams &p, int i,
                                double n, const double &o[],
                                const double &h[], const double &l[],
                                const double &c[], TurtleBar &b)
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

   bool up = h[i] > enHi;
   bool dn = l[i] < enLo;
   if(up && dn)
   {
      up = (enHi - o[i] <= o[i] - enLo);
      dn = !up;
   }
   int brk = up ? 1 : (dn ? -1 : 0);
   double brkPx = up
                  ? MathMax(o[i], enHi + p.tick)
                  : MathMin(o[i], enLo - p.tick);

   bool skipS1 = false;
   if(p.system == SYSTEM_1)
      skipS1 = UpdateVirtual(s.virt, p, brk, brkPx,
                            exHi, exLo, n, o[i], h[i], l[i]);

   bool exitedThisBar = false;
   int heldDir = s.dir;
   if(s.dir != 0)
   {
      double ch = s.dir > 0 ? exLo : exHi;
      bool channelHit = s.dir > 0
                        ? l[i] < ch
                        : h[i] > ch;
      while(s.units > 0)
      {
         double stop = s.stop[s.units - 1];
         bool stopHit = s.dir > 0
                        ? l[i] <= stop
                        : h[i] >= stop;
         if(!stopHit && !channelHit) break;

         bool byStop =
            stopHit &&
            (!channelHit || s.dir * (stop - ch) >= 0);
         double level = byStop
                        ? stop
                        : ch - s.dir * p.tick;
         b.exitDir = s.dir;
         b.exitPx = s.dir > 0
                    ? MathMin(o[i], level)
                    : MathMax(o[i], level);

         if(byStop)
         {
            s.units--;
            s.reduced = true;
            b.exitByStop = true;
         }
         else
         {
            s.units = 0;
            b.exitByChannel = true;
         }
      }
      b.exitUnitsLeft = s.units;
      if(s.units == 0)
      {
         s.dir = 0;
         s.isFailsafe = false;
         exitedThisBar = true;
      }
   }

   if(s.dir == 0 &&
      (!exitedThisBar || p.allowSameBarReversal))
   {
      int direction = 0;
      double price = 0.0;
      bool failsafe = false;

      if(p.system == SYSTEM_1)
      {
         if(brk != 0 && !skipS1)
         {
            direction = brk;
            price = brkPx;
         }
         else if(brk != 0 && skipS1)
         {
            double failsafeHigh =
               HH(h, i, FAILSAFE);
            double failsafeLow =
               LL(l, i, FAILSAFE);
            if(brk > 0 && h[i] > failsafeHigh)
            {
               direction = 1;
               price = MathMax(o[i], failsafeHigh + p.tick);
               failsafe = true;
            }
            else if(brk < 0 && l[i] < failsafeLow)
            {
               direction = -1;
               price = MathMin(o[i], failsafeLow - p.tick);
               failsafe = true;
            }
         }
      }
      else if(brk != 0)
      {
         direction = brk;
         price = brkPx;
      }

      if(exitedThisBar && direction == heldDir)
         direction = 0;

      if(direction != 0)
      {
         s.dir = direction;
         s.units = 1;
         s.reduced = false;
         s.isFailsafe = failsafe;
         s.n = n;
         s.lastFill = price;
         s.stop[0] = price - direction * 2 * s.n;
         b.entryDir = direction;
         b.entryPx = price;
         b.entryFailsafe = failsafe;
      }
   }

   while(s.dir != 0 &&
         !s.reduced &&
         s.units < MAX_UNITS)
   {
      double level =
         s.lastFill + s.dir * 0.5 * s.n;
      if(!(s.dir > 0
           ? h[i] >= level
           : l[i] <= level))
         break;

      double price = s.dir > 0
                     ? MathMax(o[i], level)
                     : MathMin(o[i], level);
      for(int k = 0; k < s.units; k++)
         s.stop[k] += s.dir * 0.5 * s.n;
      s.stop[s.units] =
         price - s.dir * 2 * s.n;
      s.lastFill = price;
      s.units++;
      b.addDir = s.dir;
      b.addPx = price;
      b.addUnits = s.units;
   }

   bool second = exitedThisBar && b.entryDir != 0;
   bool newFill = b.entryDir != 0 || b.addDir != 0;
   while(s.dir != 0)
   {
      double test = c[i];
      if(p.strictEntryBar && newFill)
         test = s.dir > 0 ? l[i] : h[i];
      if(s.dir *
         (test - s.stop[s.units - 1]) > 0)
         break;

      int direction = s.dir;
      double price = s.stop[s.units - 1];
      s.units--;
      s.reduced = true;
      if(s.units == 0)
      {
         s.dir = 0;
         s.isFailsafe = false;
      }

      if(second)
      {
         b.exit2Dir = direction;
         b.exit2Px = price;
         b.exit2UnitsLeft = s.units;
      }
      else
      {
         b.exitDir = direction;
         b.exitPx = price;
         b.exitUnitsLeft = s.units;
         b.exitByStop = true;
         b.exitByChannel = false;
      }
   }
}

#endif
