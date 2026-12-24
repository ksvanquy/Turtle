#ifndef TURTLE_ENGINE_VIRTUAL_TRADE_MQH
#define TURTLE_ENGINE_VIRTUAL_TRADE_MQH

#include <Turtle\Domain\TurtleState.mqh>

// Returns whether the last closed virtual breakout was profitable.

bool UpdateVirtual(VirtualState &v, const TurtleParams &p, int brk, double brkPx,
                   double exHi, double exLo, double n, double o, double h, double l)
{
   if(v.active)
   {
      double ch      = (v.dir > 0) ? exLo : exHi;
      bool   stopHit = (v.dir > 0) ? l <= v.stop : h >= v.stop;   // chạm stop
      bool   chHit   = (v.dir > 0) ? l < ch : h > ch;             // vượt kênh
      if(stopHit || chHit)
      {
         bool   byStop = stopHit && (!chHit || v.dir * (v.stop - ch) >= 0);
         double lv     = byStop ? v.stop : ch - v.dir * p.tick;
         double px     = (v.dir > 0) ? MathMin(o, lv) : MathMax(o, lv);
         v.lastWin    = (v.dir * (px - v.entry) > 0.0);
         v.hasHistory = true;
         v.active     = false;
         v.dir        = 0;
      }
   }

   bool prevWin = v.hasHistory && v.lastWin;

   if(!v.active && brk != 0)
   {
      v.active = true;
      v.dir    = brk;
      v.entry  = brkPx;
      v.stop   = brkPx - brk * 2.0 * n;

      // Chạm stop 2N ngay trên nến vào = lệnh thua
      if(p.strictEntryBar && (brk > 0 ? l <= v.stop : h >= v.stop))
      {
         v.lastWin    = false;
         v.hasHistory = true;
         v.active     = false;
         v.dir        = 0;
      }
   }
   return prevWin;
}

bool UpdateVirtualM1(VirtualState &v, const TurtleParams &p, int brk, int brkIndex,
                     double brkPx, double exHi, double exLo, double n,
                     const MqlRates &m1[])
{
   bool skipAtBreak = v.hasHistory && v.lastWin;
   int count = ArraySize(m1);
   for(int k = 0; k < count; k++)
   {
      if(v.active)
      {
         double ch = v.dir > 0 ? exLo : exHi;
         bool stopHit = v.dir > 0 ? m1[k].low <= v.stop : m1[k].high >= v.stop;
         bool chHit = v.dir > 0 ? m1[k].low < ch : m1[k].high > ch;
         if(stopHit || chHit)
         {
            bool byStop = stopHit && (!chHit || v.dir * (v.stop - ch) >= 0);
            double lv = byStop ? v.stop : ch - v.dir * p.tick;
            double px = v.dir > 0 ? MathMin(m1[k].open, lv) : MathMax(m1[k].open, lv);
            v.lastWin = v.dir * (px - v.entry) > 0.0;
            v.hasHistory = true;
            v.active = false;
            v.dir = 0;
         }
      }

      if(k == brkIndex && brk != 0)
      {
         skipAtBreak = v.hasHistory && v.lastWin;
         if(!v.active)
         {
            v.active = true;
            v.dir = brk;
            v.entry = brkPx;
            v.stop = brkPx - brk * 2.0 * n;
            if(p.strictEntryBar &&
               (brk > 0 ? m1[k].low <= v.stop : m1[k].high >= v.stop))
            {
               v.lastWin = false;
               v.hasHistory = true;
               v.active = false;
               v.dir = 0;
            }
         }
      }
   }
   return brkIndex >= 0 ? skipAtBreak : (v.hasHistory && v.lastWin);
}

bool UpdateVirtualTick(VirtualState &v, double exHi, double exLo,
                       double bid, double ask)
{
   if(!v.active) return false;
   double channel = v.dir > 0 ? exLo : exHi;
   bool stopHit = v.dir > 0 ? bid <= v.stop : ask >= v.stop;
   bool channelHit = v.dir > 0 ? bid < channel : ask > channel;
   if(!stopHit && !channelHit) return false;

   double fill = v.dir > 0 ? bid : ask;
   v.lastWin = v.dir * (fill - v.entry) > 0.0;
   v.hasHistory = true;
   v.active = false;
   v.dir = 0;
   return true;
}

#endif
