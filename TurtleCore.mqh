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
};

int    TurtleEntryLen(ENUM_TURTLE sys) { return sys == SYSTEM_1 ? 20 : 55; }
int    TurtleExitLen(ENUM_TURTLE sys)  { return sys == SYSTEM_1 ? 10 : 20; }
double HH(const double &h[], int i, int len) { return h[ArrayMaximum(h, i - len, len)]; }
double LL(const double &l[], int i, int len) { return l[ArrayMinimum(l, i - len, len)]; }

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

// Số lot của 1 Unit. capital = vốn dùng để tính rủi ro
double TurtleUnitLots(string symbol, double n, double capital, double riskPercent)
{
   double tv   = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_VALUE_LOSS);
   double ts   = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_SIZE);
   double step = SymbolInfoDouble(symbol, SYMBOL_VOLUME_STEP);
   if(n <= 0 || tv <= 0 || ts <= 0 || step <= 0) return 0;
   double lots = capital * riskPercent / 100.0 / (n / ts * tv);
   lots = MathFloor(lots / step + 1e-8) * step;
   if(lots < SymbolInfoDouble(symbol, SYMBOL_VOLUME_MIN)) return 0;
   return MathMin(lots, SymbolInfoDouble(symbol, SYMBOL_VOLUME_MAX));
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
#endif