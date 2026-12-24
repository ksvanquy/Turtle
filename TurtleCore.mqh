//+------------------------------------------------------------------+
//| TurtleCore.mqh - logic Turtle dùng chung cho Indicator và EA     |
//| Không chứa input, buffer, nhãn hay lệnh giao dịch.               |
//| Mảng giá phải theo thứ tự cũ -> mới (ArraySetAsSeries = false).  |
//+------------------------------------------------------------------+
#ifndef TURTLE_CORE_MQH
#define TURTLE_CORE_MQH

enum ENUM_TURTLE { SYSTEM_1 = 1, SYSTEM_2 = 2 };

const int N_PERIOD = 20, MAX_UNITS = 4, FAILSAFE = 55;

struct TurtleParams
{
   ENUM_TURTLE system;
   bool        allowSameBarReversal;
   bool        strictEntryBar;
   double      tick;                 // SYMBOL_TRADE_TICK_SIZE
};

struct VirtualState
{
   bool   active;
   int    dir;
   double entry;
   double stop;
   bool   lastWin;
   bool   hasHistory;
};

struct State
{
   int          dir;
   int          units;
   bool         reduced;
   bool         isFailsafe;
   double       n;
   double       lastFill;
   double       stop[4];
   VirtualState virt;
};

// Những gì xảy ra trên một nến (dir = 0 nghĩa là không có sự kiện)
struct TurtleBar
{
   double enHi, enLo, exHi, exLo;

   int    entryDir;
   double entryPx;
   bool   entryFailsafe;

   int    addDir;        // chỉ giữ lần nhồi cuối trên nến
   double addPx;
   int    addUnits;      // tổng Unit sau lần nhồi

   int    exitDir;       // thoát của vị thế đang giữ
   double exitPx;
   bool   exitByStop;
   bool   exitByChannel;
   int    exitUnitsLeft;

   int    exit2Dir;      // lệnh vừa đảo chiều bị stop ngay
   double exit2Px;
   int    exit2UnitsLeft;
   bool   exit2ByChannel;
};

int    TurtleEntryLen(ENUM_TURTLE sys) { return sys == SYSTEM_1 ? 20 : 55; }
int    TurtleExitLen(ENUM_TURTLE sys)  { return sys == SYSTEM_1 ? 10 : 20; }
double HH(const double &h[], int i, int len) { return h[ArrayMaximum(h, i - len, len)]; }
double LL(const double &l[], int i, int len) { return l[ArrayMinimum(l, i - len, len)]; }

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

// N tại nến i. Trả EMPTY_VALUE khi chưa đủ dữ liệu
double TurtleN(int i, double prevN, const double &h[], const double &l[], const double &c[])
{
   if(i < N_PERIOD) return EMPTY_VALUE;
   if(i == N_PERIOD)
   {
      double sum = 0;
      for(int k = 1; k <= N_PERIOD; k++)
         sum += MathMax(h[k], c[k - 1]) - MathMin(l[k], c[k - 1]);
      return sum / N_PERIOD;
   }
   double tr = MathMax(h[i], c[i - 1]) - MathMin(l[i], c[i - 1]);
   return ((N_PERIOD - 1) * prevN + tr) / N_PERIOD;
}

double TurtleUnitLotsFromSpec(double n, double capital, double riskPercent,
                              double tickValueLoss, double tickSize, double volumeStep,
                              double volumeMin, double volumeMax)
{
   if(n <= 0 || tickValueLoss <= 0 || tickSize <= 0 || volumeStep <= 0) return 0;
   double lots = capital * riskPercent / 100.0 / (n / tickSize * tickValueLoss);
   lots = MathFloor(lots / volumeStep + 1e-8) * volumeStep;
   if(lots < volumeMin) return 0;
   return MathMin(lots, volumeMax);
}

// Số lot của 1 Unit. capital = vốn dùng để tính rủi ro
double TurtleUnitLots(string symbol, double n, double capital, double riskPercent)
{
   double tv   = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_VALUE_LOSS);
   double ts   = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_SIZE);
   double step = SymbolInfoDouble(symbol, SYMBOL_VOLUME_STEP);
   double minLot = SymbolInfoDouble(symbol, SYMBOL_VOLUME_MIN);
   double maxLot = SymbolInfoDouble(symbol, SYMBOL_VOLUME_MAX);
   return TurtleUnitLotsFromSpec(n, capital, riskPercent, tv, ts, step, minLot, maxLot);
}

// Trả về: breakout gần nhất ĐÃ ĐÓNG có thắng hay không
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

// Xử lý nến i (i >= FAILSAFE). n = N của nến i-1
void TurtleStep(State &s, const TurtleParams &p, int i, double n,
                const double &o[], const double &h[], const double &l[], const double &c[],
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

void TurtleRecordStop(State &s, TurtleBar &b, bool second)
{
   int d = s.dir;
   double px = s.stop[s.units - 1];
   s.units--;
   s.reduced = true;
   if(s.units == 0) { s.dir = 0; s.isFailsafe = false; }

   if(second)
   {
      b.exit2Dir = d;
      b.exit2Px = px;
      b.exit2UnitsLeft = s.units;
   }
   else
   {
      b.exitDir = d;
      b.exitPx = px;
      b.exitUnitsLeft = s.units;
      b.exitByStop = true;
      b.exitByChannel = false;
   }
}

// Xử lý nến timeframe chính bằng chuỗi nến M1; mọi mức kênh và N vẫn lấy từ timeframe chính.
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
#endif