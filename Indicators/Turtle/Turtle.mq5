//+------------------------------------------------------------------+
//| Turtle indicator - shared logic is organized under Include/Turtle |
//+------------------------------------------------------------------+
#property version   "1.90"
#property indicator_chart_window
#property indicator_buffers 12
#property indicator_plots   12

#property indicator_label1  "Entry High"
#property indicator_type1   DRAW_LINE
#property indicator_color1  C'41,98,255'
#property indicator_style1  STYLE_SOLID
#property indicator_width1  1
#property indicator_label2  "Entry Low"
#property indicator_type2   DRAW_LINE
#property indicator_color2  C'41,98,255'
#property indicator_style2  STYLE_SOLID
#property indicator_width2  1
#property indicator_label3  "Exit High"
#property indicator_type3   DRAW_LINE
#property indicator_color3  C'255,152,0'
#property indicator_style3  STYLE_DOT
#property indicator_width3  1
#property indicator_label4  "Exit Low"
#property indicator_type4   DRAW_LINE
#property indicator_color4  C'255,152,0'
#property indicator_style4  STYLE_DOT
#property indicator_width4  1
#property indicator_label5  "Stop 2N"
#property indicator_type5   DRAW_LINE
#property indicator_color5  C'233,30,99'
#property indicator_style5  STYLE_DASH
#property indicator_width5  1
#property indicator_label6  "Buy"
#property indicator_type6   DRAW_ARROW
#property indicator_color6  C'38,166,154'
#property indicator_width6  2
#property indicator_label7  "Sell"
#property indicator_type7   DRAW_ARROW
#property indicator_color7  C'239,83,80'
#property indicator_width7  2
#property indicator_label8  "Add Buy"
#property indicator_type8   DRAW_ARROW
#property indicator_color8  C'38,166,154'
#property indicator_width8  2
#property indicator_label9  "Add Sell"
#property indicator_type9   DRAW_ARROW
#property indicator_color9  C'239,83,80'
#property indicator_width9  2
#property indicator_label10 "Exit/Stop"
#property indicator_type10  DRAW_ARROW
#property indicator_color10 C'255,152,0'
#property indicator_width10 2
#property indicator_label11 "N"
#property indicator_type11  DRAW_NONE
#property indicator_label12 "Exit/Stop 2"
#property indicator_type12  DRAW_ARROW
#property indicator_color12 C'255,152,0'
#property indicator_width12 2

#include <Turtle\Engine\TurtleEngine.mqh>
#include <Turtle\Risk\UnitSizing.mqh>

input ENUM_TURTLE_EXECUTION_MODE InpExecutionMode = EXECUTION_MODE_PRESENT; // Replay mode
input ENUM_TURTLE InpSystem               = SYSTEM_1; // Hệ thống
input double      InpRiskPercent          = 1.0;      // Rủi ro tối đa tại stop 2N (% equity)
input bool        InpAlerts               = true;     // Cảnh báo
input bool        InpShowLabels           = true;     // Hiện nhãn chuẩn Turtle
input bool        InpShowAddLabels        = true;     // Hiện nhãn nhồi 2U-4U
input bool        InpAllowSameBarReversal = true;     // Cho phép đảo chiều ngay trên nến thoát
input int         InpLabelLookback        = 300;      // Số nến gần nhất gắn nhãn (0 = toàn bộ)
input bool        InpStrictEntryBar       = true;     // Nến vào/nhồi: râu nến chạm stop = bị stop
input int         InpFontSize             = 8;        // Cỡ chữ chuẩn thống nhất (8)
input int         InpLabelGapPx           = 6;        // Khoảng cách nhãn tới nến (pixel)
input int         InpM1RetrySeconds       = 2;        // Chu kỳ retry tải M1
input int         InpReplayLookbackDays   = 55;       // Giới hạn replay M1 gần nhất

const string LBL_PREFIX = "TRTL_LBL_";
const string FONT_NAME  = "Segoe UI Semibold";

// Bảng màu: mỗi ý nghĩa một màu, trùng với màu plot
const color CLR_LONG  = C'38,166,154';   // LONG, FS55 LONG
const color CLR_SHORT = C'239,83,80';    // SHORT, FS55 SHORT
const color CLR_ADD   = C'0,188,212';    // nhồi 2U-4U
const color CLR_EXIT  = C'255,152,0';    // STOP 2N, EXIT 10D/20D
const color CLR_STOP  = C'233,30,99';    // đường và mức stop 2N

double EnHi[], EnLo[], ExHi[], ExLo[], StopLine[], BuyA[], SellA[];
double AddBuyA[], AddSellA[], ExitA[], NBuf[], Exit2A[];

State        g_state;
TurtleParams g_params;
int      g_next = 1;
int      g_replayStartIndex = 1;
string   g_lastKey = "";
string   g_alerted = "";     // các trạng thái đã cảnh báo trong nến hiện tại
datetime g_alertBar = 0;
int      g_createdLabels = 0;
string   g_m1Status = "Chưa xác minh";
string   g_barReason = "Chưa có sự kiện";
string   g_lastM1Issue = "";
datetime g_m1RetryTime = 0;

color  DirColor(int dir) { return dir > 0 ? CLR_LONG : CLR_SHORT; }

void PutText(string key, datetime t, double price, string text, color clr, int anchor)
{
   if(!InpShowLabels) return;
   string name = LBL_PREFIX + key;
   int sz = MathMax(7, MathMin(12, InpFontSize));

   if(ObjectFind(0, name) < 0)
   {
      if(!ObjectCreate(0, name, OBJ_TEXT, 0, t, price)) return;
      g_createdLabels++;
      ObjectSetString(0, name, OBJPROP_FONT, FONT_NAME);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_BACK, false);
   }
   else
   {
      datetime curT = (datetime)ObjectGetInteger(0, name, OBJPROP_TIME, 0);
      double   curP = ObjectGetDouble(0, name, OBJPROP_PRICE, 0);
      if(curT != t || MathAbs(curP - price) > _Point * 0.5)
         ObjectMove(0, name, 0, t, price);
   }

   if(ObjectGetString(0, name, OBJPROP_TEXT) != text)
      ObjectSetString(0, name, OBJPROP_TEXT, text);
   if((int)ObjectGetInteger(0, name, OBJPROP_FONTSIZE) != sz)
      ObjectSetInteger(0, name, OBJPROP_FONTSIZE, sz);
   if((color)ObjectGetInteger(0, name, OBJPROP_COLOR) != clr)
      ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   if((int)ObjectGetInteger(0, name, OBJPROP_ANCHOR) != anchor)
      ObjectSetInteger(0, name, OBJPROP_ANCHOR, anchor);
}

void AppendBarLabel(string &bucket, const string code)
{
   if(StringLen(bucket) == 0)
      bucket = code;
   else if(StringFind(bucket, code) < 0)
      bucket += "·" + code;
}

struct Lbl { datetime t; double price; bool below; string key; string text; color clr; };
Lbl g_lbls[];
int g_lblCount = 0;

void AddLabel(string key, datetime t, double price, bool below, string text, color clr)
{
   ArrayResize(g_lbls, g_lblCount + 1, 256);
   g_lbls[g_lblCount].t     = t;
   g_lbls[g_lblCount].price = price;
   g_lbls[g_lblCount].below = below;
   g_lbls[g_lblCount].key   = key;
   g_lbls[g_lblCount].text  = text;
   g_lbls[g_lblCount].clr   = clr;
   g_lblCount++;
}

// Đặt nhãn bên trái dot/mũi tên, đẩy tiếp nếu đụng nhãn đã đặt
void LayoutLabels()
{
   if(!InpShowLabels || g_lblCount == 0) return;
   int    ppb   = 1 << (int)ChartGetInteger(0, CHART_SCALE);   // pixel mỗi nến
   int    hpx   = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   double range = ChartGetDouble(0, CHART_PRICE_MAX, 0) - ChartGetDouble(0, CHART_PRICE_MIN, 0);
   if(hpx <= 0 || range <= 0) return;
   double ppp = range / hpx;                                   // giá mỗi pixel
   TextSetFont(FONT_NAME, -10 * MathMax(7, MathMin(12, InpFontSize)));

   double bx0[], bx1[], by0[], by1[];
   ArrayResize(bx0, g_lblCount); ArrayResize(bx1, g_lblCount);
   ArrayResize(by0, g_lblCount); ArrayResize(by1, g_lblCount);
   int placed = 0;
   int gap    = MathMax(3, InpLabelGapPx);   // < 3 sẽ lặp vô hạn

   for(int k = 0; k < g_lblCount; k++)
   {
      int shift = iBarShift(_Symbol, _Period, g_lbls[k].t);
      if(shift < 0) continue;
      uint w = 0, h = 0;
      TextGetSize(g_lbls[k].text, w, h);

      // nhãn chỉ đặt được tại đầu nến nên làm tròn sang trái trước khi xét va chạm
      double x0 = MathFloor((-(double)shift * ppb - gap - (double)w) / ppb) * ppb;
      double x1 = x0 + (double)w;
      double y0 = g_lbls[k].price - (h * 0.5) * ppp;
      double y1 = g_lbls[k].price + (h * 0.5) * ppp;

      bool moved = true;
      while(moved)
      {
         moved = false;
         for(int j = 0; j < placed; j++)
            if(x0 < bx1[j] + 3 && x1 + 3 > bx0[j] && y0 < by1[j] + 2 * ppp && y1 + 2 * ppp > by0[j])
            {
               x0 = MathFloor((bx0[j] - gap - (double)w) / ppb) * ppb;
               x1 = x0 + (double)w;
               moved = true;
               break;
            }
      }
      bx0[placed] = x0; bx1[placed] = x1; by0[placed] = y0; by1[placed] = y1;
      placed++;

      int idx = (int)MathRound(-x0 / ppb);
      datetime tLeft = iTime(_Symbol, _Period, MathMin(iBars(_Symbol, _Period) - 1, idx));
      if(tLeft == 0) tLeft = g_lbls[k].t;

      PutText(g_lbls[k].key, tLeft, g_lbls[k].price, g_lbls[k].text, g_lbls[k].clr, ANCHOR_LEFT);
   }
}

void LayoutLiveLabels()
{
   string channelName = LBL_PREFIX + "LIVE_CH";
   string stopName    = LBL_PREFIX + "LIVE_SL";
   if(ObjectFind(0, channelName) < 0 || ObjectFind(0, stopName) < 0) return;

   datetime channelTime = (datetime)ObjectGetInteger(0, channelName, OBJPROP_TIME, 0);
   double channelPrice  = ObjectGetDouble(0, channelName, OBJPROP_PRICE, 0);
   double stopPrice     = ObjectGetDouble(0, stopName, OBJPROP_PRICE, 0);
   string channelText   = ObjectGetString(0, channelName, OBJPROP_TEXT);
   string stopText      = ObjectGetString(0, stopName, OBJPROP_TEXT);

   TextSetFont(FONT_NAME, -10 * MathMax(7, MathMin(12, InpFontSize)));
   uint channelWidth = 0, channelHeight = 0, stopWidth = 0, stopHeight = 0;
   TextGetSize(channelText, channelWidth, channelHeight);
   TextGetSize(stopText, stopWidth, stopHeight);

   int chartHeight = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   double range = ChartGetDouble(0, CHART_PRICE_MAX, 0) -
                  ChartGetDouble(0, CHART_PRICE_MIN, 0);
   if(chartHeight <= 0 || range <= 0) return;

   double minPriceGap = ((channelHeight + stopHeight) * 0.5 +
                         MathMax(3, InpLabelGapPx)) * range / chartHeight;
   if(MathAbs(channelPrice - stopPrice) >= minPriceGap)
   {
      ObjectMove(0, stopName, 0, channelTime, stopPrice);
      return;
   }

   int bars = iBars(_Symbol, _Period);
   int shift = iBarShift(_Symbol, _Period, channelTime);
   if(bars <= 0 || shift < 0) return;

   int pixelsPerBar = 1 << (int)ChartGetInteger(0, CHART_SCALE);
   int gap = MathMax(3, InpLabelGapPx);
   int labelWidth = (int)MathMax(channelWidth, stopWidth);
   int barsLeft = (int)MathCeil((labelWidth + gap) / (double)pixelsPerBar);
   int stopShift = MathMin(bars - 1, shift + barsLeft);
   datetime stopTime = iTime(_Symbol, _Period, stopShift);
   if(stopTime != 0)
      ObjectMove(0, stopName, 0, stopTime, stopPrice);
}

void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
{
   if(id != CHARTEVENT_CHART_CHANGE) return;
   LayoutLabels();
   LayoutLiveLabels();
   ChartRedraw();
}

void ClearLabels()
{
   g_lblCount = 0;
   ObjectsDeleteAll(0, LBL_PREFIX);
   g_createdLabels = 0;
}

void ClearBuffersFrom(int start, int total)
{
   for(int i = start; i < total; i++)
   {
      EnHi[i] = EnLo[i] = ExHi[i] = ExLo[i] = StopLine[i] = EMPTY_VALUE;
      BuyA[i] = SellA[i] = AddBuyA[i] = AddSellA[i] = EMPTY_VALUE;
      ExitA[i] = Exit2A[i] = NBuf[i] = EMPTY_VALUE;
   }
}

int OnInit()
{
   g_params.system               = InpSystem;
   g_params.allowSameBarReversal = InpAllowSameBarReversal;
   g_params.strictEntryBar       = InpStrictEntryBar;
   g_params.tick                 = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   g_params.executionPolicy      = CONSERVATIVE_BACKTEST;
   g_params.executionMode        = InpExecutionMode;

   SetIndexBuffer(0, EnHi);     SetIndexBuffer(1, EnLo);
   SetIndexBuffer(2, ExHi);     SetIndexBuffer(3, ExLo);
   SetIndexBuffer(4, StopLine); SetIndexBuffer(5, BuyA);
   SetIndexBuffer(6, SellA);    SetIndexBuffer(7, AddBuyA);
   SetIndexBuffer(8, AddSellA); SetIndexBuffer(9, ExitA);
   SetIndexBuffer(10, NBuf);   SetIndexBuffer(11, Exit2A);
   for(int p = 0; p < 12; p++)
      PlotIndexSetDouble(p, PLOT_EMPTY_VALUE, EMPTY_VALUE);

   PlotIndexSetInteger(5, PLOT_ARROW, 233);
   PlotIndexSetInteger(5, PLOT_ARROW_SHIFT, 10);
   PlotIndexSetInteger(6, PLOT_ARROW, 234);
   PlotIndexSetInteger(6, PLOT_ARROW_SHIFT, -10);
   PlotIndexSetInteger(7, PLOT_ARROW, 159);
   PlotIndexSetInteger(7, PLOT_ARROW_SHIFT, 0);
   PlotIndexSetInteger(8, PLOT_ARROW, 159);
   PlotIndexSetInteger(8, PLOT_ARROW_SHIFT, 0);
   PlotIndexSetInteger(9, PLOT_ARROW, 251);
   PlotIndexSetInteger(9, PLOT_ARROW_SHIFT, 0);
   PlotIndexSetInteger(11, PLOT_ARROW, 251);
   PlotIndexSetInteger(11, PLOT_ARROW_SHIFT, 0);

   IndicatorSetString(INDICATOR_SHORTNAME, "Turtle S" + IntegerToString((int)InpSystem) + " v1.90");
   int retrySeconds = InpM1RetrySeconds < 1 ? 1 : InpM1RetrySeconds;
   if(!EventSetTimer(retrySeconds))
      PrintFormat("Turtle: failed to start M1 retry timer (error=%d)",
                  GetLastError());
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   EventKillTimer();
   ClearLabels();
   Comment("");
}

void OnTimer()
{
   if(InpExecutionMode == EXECUTION_MODE_HISTORICAL) return;
   if(g_m1RetryTime <= 0) return;

   MqlRates retryM1[];
   ArraySetAsSeries(retryM1, false);
   datetime retryEnd = g_m1RetryTime +
                       (PeriodSeconds(_Period) > 0
                        ? PeriodSeconds(_Period) - 1
                        : 86400);
   int copied = CopyRates(_Symbol, PERIOD_M1,
                          g_m1RetryTime, retryEnd, retryM1);
   if(copied >= 0)
   {
      PrintFormat("Turtle M1 retry: %s | CopyRates=%d",
                  TimeToString(g_m1RetryTime,
                               TIME_DATE | TIME_MINUTES),
                  copied);
      ZeroMemory(g_state);
      g_next = g_replayStartIndex;
      g_lastM1Issue = "";
      ChartRedraw(0);
   }
}

// Nhãn vào/nhồi: tổng số Unit đang giữ (hướng đã thể hiện bằng màu)
string UnitCode(int units, bool isFailsafe)
{
   return (isFailsafe ? "FS55 " : "") + IntegerToString(units) + "U";
}

// Nhãn stop: ghi số Unit còn lại nếu chỉ thoát một phần
string StopCode(int unitsLeft)
{
   return unitsLeft > 0 ? "STOP 2N →" + IntegerToString(unitsLeft) + "U" : "STOP 2N";
}

void AppendReason(string &reason, const string detail)
{
   if(StringLen(reason) > 0) reason += "; ";
   reason += detail;
}

void SetBarReason(const State &s, const TurtleBar &b)
{
   string reason = "";
   if(s.dir == 0)
   {
      if(b.exit2Dir != 0)
      {
         if(b.exit2ByChannel)
            AppendReason(reason, InpSystem == SYSTEM_1 ? "FLAT do EXIT 10D sau đảo chiều"
                                                       : "FLAT do EXIT 20D sau đảo chiều");
         else
            AppendReason(reason, "FLAT do STOP 2N sau đảo chiều");
      }
      else if(b.exitByStop)
         AppendReason(reason, "FLAT do " + StopCode(b.exitUnitsLeft));
      else if(b.exitByChannel)
         AppendReason(reason, InpSystem == SYSTEM_1 ? "FLAT do EXIT 10D" : "FLAT do EXIT 20D");
      else
         AppendReason(reason, "Không có Entry đủ điều kiện; replay M1 hoàn tất");
   }
   else
   {
      if(b.exitByStop) AppendReason(reason, StopCode(b.exitUnitsLeft));
      if(b.exitByChannel)
         AppendReason(reason, InpSystem == SYSTEM_1 ? "EXIT 10D" : "EXIT 20D");
   }
   if(b.entryDir != 0)
   {
      string entryReason = b.entryDir > 0 ? "Entry LONG" : "Entry SHORT";
      if(b.entryFailsafe) entryReason += " FS55";
      AppendReason(reason, entryReason);
   }
   if(b.addDir != 0)
      AppendReason(reason, "Add " + IntegerToString(b.addUnits) + "U");

   if(StringLen(reason) == 0) reason = "Không có sự kiện mới; giữ vị thế";
   g_barReason = reason;
}

void ReportM1Issue()
{
   if(g_lastM1Issue == g_m1Status) return;
   string message = _Symbol + ": Turtle M1 replay bị chặn | " + g_m1Status;
   Print(message);
   if(InpAlerts) Alert(message);
   g_lastM1Issue = g_m1Status;
}

bool Step(State &s, int i, int total,
          const datetime &t[], const double &o[], const double &h[],
          const double &l[], const double &c[])
{
   EnHi[i] = EnLo[i] = ExHi[i] = ExLo[i] = StopLine[i] = EMPTY_VALUE;
   BuyA[i] = SellA[i] = AddBuyA[i] = AddSellA[i] = EMPTY_VALUE;
   ExitA[i] = Exit2A[i] = EMPTY_VALUE;

   NBuf[i] = TurtleN(i, i > N_PERIOD ? NBuf[i - 1] : 0, h, l, c);
   if(i < FAILSAFE) return true;

   MqlRates m1[];
   ArraySetAsSeries(m1, false);
   datetime m1End = i < total - 1 ? t[i + 1] - 1 : TimeCurrent();
   ResetLastError();
   int copied = CopyRates(_Symbol, PERIOD_M1, t[i], m1End, m1);
   if(copied <= 0)
   {
      int err = GetLastError();
      g_m1RetryTime = t[i];
      g_m1Status = StringFormat(
         "Thiếu M1 tại %s (CopyRates=%d, lỗi=%d; tải/lấy history M1 và thử lại)",
         TimeToString(t[i], TIME_DATE | TIME_MINUTES), copied, err);
      EnHi[i] = HH(h, i, TurtleEntryLen(g_params.system));
      EnLo[i] = LL(l, i, TurtleEntryLen(g_params.system));
      ExHi[i] = HH(h, i, TurtleExitLen(g_params.system));
      ExLo[i] = LL(l, i, TurtleExitLen(g_params.system));
      return false;
   }
   double tolerance = MathMax(_Point, g_params.tick) * 0.5;
   if(!TurtleM1MatchesPrimaryBar(m1, copied, o[i], h[i], l[i], c[i], tolerance))
   {
      g_m1RetryTime = t[i];
      g_m1Status = StringFormat("OHLC M1 không khớp nến chính tại %s",
                                TimeToString(t[i], TIME_DATE | TIME_MINUTES));
      EnHi[i] = HH(h, i, TurtleEntryLen(g_params.system));
      EnLo[i] = LL(l, i, TurtleEntryLen(g_params.system));
      ExHi[i] = HH(h, i, TurtleExitLen(g_params.system));
      ExLo[i] = LL(l, i, TurtleExitLen(g_params.system));
      return false;
   }

   TurtleBar b;
   ExecutionResult executionResult;
   if(!TurtleStepM1Resolved(s, g_params, i, NBuf[i - 1],
                            h, l, m1, b,
                            g_params.executionPolicy,
                            executionResult))
   {
      g_m1RetryTime = t[i];
      g_m1Status = StringFormat(
         "Execution blocked: %s | %s | %s",
         ExecutionEvidenceStatusToString(executionResult.evidence.status),
         ExecutionUnavailableReasonToString(
            executionResult.evidence.unavailableReason),
         executionResult.trace);
      EnHi[i] = b.enHi; EnLo[i] = b.enLo;
      ExHi[i] = b.exHi; ExLo[i] = b.exLo;
      if(b.enHi == 0.0)
      {
         EnHi[i] = HH(h, i, TurtleEntryLen(g_params.system));
         EnLo[i] = LL(l, i, TurtleEntryLen(g_params.system));
         ExHi[i] = HH(h, i, TurtleExitLen(g_params.system));
         ExLo[i] = LL(l, i, TurtleExitLen(g_params.system));
      }
      return false;
   }
   g_m1Status = "Đã replay bằng M1";
   g_lastM1Issue = "";
   g_m1RetryTime = 0;
   SetBarReason(s, b);

   EnHi[i] = b.enHi; EnLo[i] = b.enLo; ExHi[i] = b.exHi; ExLo[i] = b.exLo;
   if(b.entryDir > 0)      BuyA[i]  = b.entryPx;
   else if(b.entryDir < 0) SellA[i] = b.entryPx;
   if(b.addDir > 0)        AddBuyA[i]  = b.addPx;
   else if(b.addDir < 0)   AddSellA[i] = b.addPx;
   if(b.exitDir != 0)      ExitA[i]  = b.exitPx;
   if(b.exit2Dir != 0)     Exit2A[i] = b.exit2Px;
   if(s.dir != 0)          StopLine[i] = s.stop[s.units - 1];

   bool inLookback = (InpLabelLookback <= 0) || (i >= total - InpLabelLookback);
   if(!InpShowLabels || i >= total - 1 || !inLookback) return true;

   // Quy tắc vị trí: nhãn đặt bên trái dot/mũi tên tương ứng
   string id = IntegerToString(i);
   if(b.exitDir != 0 && b.exitPx > 0)
   {
      string lbl = "";
      if(b.exitByStop)    AppendBarLabel(lbl, StopCode(b.exitUnitsLeft));
      if(b.exitByChannel) AppendBarLabel(lbl, InpSystem == SYSTEM_1 ? "EXIT 10D" : "EXIT 20D");
      AddLabel("EX_" + id, t[i], b.exitPx, b.exitDir < 0, lbl, DirColor(b.exitDir));
   }
   if(b.exit2Dir != 0 && b.exit2Px > 0)
   {
      string exit2Label = b.exit2ByChannel
                          ? (InpSystem == SYSTEM_1 ? "EXIT 10D" : "EXIT 20D")
                          : StopCode(b.exit2UnitsLeft);
      AddLabel("EX2_" + id, t[i], b.exit2Px, b.exit2Dir < 0, exit2Label, DirColor(b.exit2Dir));
   }
   if(b.entryDir != 0 && b.entryPx > 0)
      AddLabel("EN_" + id, t[i], b.entryPx, b.entryDir > 0, UnitCode(1, b.entryFailsafe), DirColor(b.entryDir));
   if(InpShowAddLabels && b.addDir != 0 && b.addPx > 0)
      AddLabel("ADD_" + id, t[i], b.addPx, b.addDir > 0, UnitCode(b.addUnits, false), DirColor(b.addDir));
   return true;
}

// Draw channels/N after replay becomes unavailable. This path does not update
// Turtle state and does not create Entry/Add/Stop/Exit events.
void StepDisplayOnly(int i, const double &h[],
                     const double &l[], const double &c[])
{
   EnHi[i] = EnLo[i] = ExHi[i] = ExLo[i] = EMPTY_VALUE;
   BuyA[i] = SellA[i] = AddBuyA[i] = AddSellA[i] = EMPTY_VALUE;
   ExitA[i] = Exit2A[i] = StopLine[i] = EMPTY_VALUE;

   NBuf[i] = TurtleN(i, i > N_PERIOD ? NBuf[i - 1] : 0,
                     h, l, c);
   if(i < FAILSAFE) return;

   EnHi[i] = HH(h, i, TurtleEntryLen(g_params.system));
   EnLo[i] = LL(l, i, TurtleEntryLen(g_params.system));
   ExHi[i] = HH(h, i, TurtleExitLen(g_params.system));
   ExLo[i] = LL(l, i, TurtleExitLen(g_params.system));
}

bool StepHistorical(State &s, int i, int total,
                    const datetime &t[], const double &o[],
                    const double &h[], const double &l[],
                    const double &c[])
{
   EnHi[i] = EnLo[i] = ExHi[i] = ExLo[i] = EMPTY_VALUE;
   StopLine[i] = EMPTY_VALUE;
   BuyA[i] = SellA[i] = AddBuyA[i] = AddSellA[i] = EMPTY_VALUE;
   ExitA[i] = Exit2A[i] = EMPTY_VALUE;

   NBuf[i] = TurtleN(i, i > N_PERIOD ? NBuf[i - 1] : 0,
                     h, l, c);
   if(i < FAILSAFE) return true;

   TurtleBar b;
   TurtleStepHistoricalOHLCOnly(s, g_params, i,
                                NBuf[i - 1], o, h, l, c, b);
   g_m1Status = "HISTORICAL | PRIMARY_OHLC-only; fill not execution evidence";

   EnHi[i] = b.enHi; EnLo[i] = b.enLo;
   ExHi[i] = b.exHi; ExLo[i] = b.exLo;
   if(b.entryDir > 0) BuyA[i] = b.entryPx;
   else if(b.entryDir < 0) SellA[i] = b.entryPx;
   if(b.addDir > 0) AddBuyA[i] = b.addPx;
   else if(b.addDir < 0) AddSellA[i] = b.addPx;
   if(b.exitDir != 0) ExitA[i] = b.exitPx;
   if(b.exit2Dir != 0) Exit2A[i] = b.exit2Px;
   if(s.dir != 0) StopLine[i] = s.stop[s.units - 1];

   SetBarReason(s, b);
   if(InpShowLabels)
   {
      string id = "H_" + IntegerToString(i);
      if(b.exitDir != 0 && b.exitPx > 0)
      {
         string lbl = "";
         if(b.exitByStop) AppendBarLabel(lbl, StopCode(b.exitUnitsLeft));
         if(b.exitByChannel) AppendBarLabel(lbl, InpSystem == SYSTEM_1 ? "EXIT 10D" : "EXIT 20D");
         AddLabel("EX_" + id, t[i], b.exitPx, b.exitDir < 0,
                  lbl, DirColor(b.exitDir));
      }
      if(b.entryDir != 0 && b.entryPx > 0)
         AddLabel("EN_" + id, t[i], b.entryPx, b.entryDir > 0,
                  UnitCode(1, b.entryFailsafe), DirColor(b.entryDir));
      if(InpShowAddLabels && b.addDir != 0 && b.addPx > 0)
         AddLabel("ADD_" + id, t[i], b.addPx, b.addDir > 0,
                  UnitCode(b.addUnits, false), DirColor(b.addDir));
   }
   return true;
}

int ReplayStartIndex(const datetime &time[], int total)
{
   int lookbackDays = InpReplayLookbackDays;
   if(lookbackDays < 1) lookbackDays = 55;
   datetime latest = time[total - 1];
   datetime earliest = latest - lookbackDays * 86400;

   for(int i = FAILSAFE; i < total - 1; i++)
   {
      if(time[i] >= earliest)
         return i;
   }
   return MathMax(FAILSAFE, total - 2);
}

int OnCalculate(const int rates_total, const int prev_calculated,
                const datetime &time[], const double &open[], const double &high[],
                const double &low[], const double &close[], const long &tick_volume[],
                const long &volume[], const int &spread[])
{
   if(rates_total < FAILSAFE + 2) return 0;
   ArraySetAsSeries(time, false);  ArraySetAsSeries(open, false);
   ArraySetAsSeries(high, false);  ArraySetAsSeries(low, false);
   ArraySetAsSeries(close, false);

   bool first = (prev_calculated == 0);
   if(first)
   {
      ClearLabels();
      ZeroMemory(g_state);
      if(InpExecutionMode == EXECUTION_MODE_HISTORICAL)
      {
         g_replayStartIndex = MathMax(1, FAILSAFE);
         g_next = g_replayStartIndex;
         g_m1Status = "HISTORICAL | PRIMARY_OHLC-only";
      }
      else
      {
         g_replayStartIndex = ReplayStartIndex(time, rates_total);
         g_next = g_replayStartIndex;
         g_m1Status = "Đang tải dữ liệu M1";
      }
      g_barReason = "Chưa có sự kiện";
      g_lastM1Issue = "";
      g_m1RetryTime = 0;
      NBuf[0] = EMPTY_VALUE;
   }

   for(int i = 1; i < rates_total - 1; i++)
      NBuf[i] = TurtleN(i, i > N_PERIOD ? NBuf[i - 1] : 0.0,
                        high, low, close);

   if(first)
   {
      for(int i = 1; i < g_replayStartIndex; i++)
         StepDisplayOnly(i, high, low, close);
   }

   int before = g_lblCount;

   while(g_next < rates_total - 1)
   {
      if(InpExecutionMode == EXECUTION_MODE_HISTORICAL)
      {
         if(!StepHistorical(g_state, g_next, rates_total, time, open,
                            high, low, close))
            break;
      }
      else
      {
         if(!Step(g_state, g_next, rates_total, time, open, high, low, close))
            break;
      }
      g_next++;
   }

   if(first || g_lblCount != before) LayoutLabels();
   if(g_next < rates_total - 1)
   {
      for(int i = g_next; i < rates_total - 1; i++)
         StepDisplayOnly(i, high, low, close);
      StepDisplayOnly(rates_total - 1, high, low, close);
      ReportM1Issue();
      Comment("Turtle | Replay dừng: ", g_m1Status,
              "\nChỉ hiển thị kênh/N; không tạo state hoặc tín hiệu mới.");
      return rates_total;
   }

   int last = rates_total - 1;
   State live = g_state;
   bool currentProcessed = true;
   if(InpExecutionMode == EXECUTION_MODE_HISTORICAL)
      currentProcessed = StepHistorical(live, last, rates_total, time,
                                        open, high, low, close);
   else
      currentProcessed = Step(live, last, rates_total, time, open,
                              high, low, close);
   if(!currentProcessed)
   {
      ReportM1Issue();
      Comment("Turtle | Trạng thái lịch sử đã xác minh; nến hiện tại chưa được xử lý: ",
              g_m1Status);
      return rates_total;
   }

   if(InpShowLabels)
   {
      string chName = (InpSystem == SYSTEM_1) ? "EXIT 10D" : "EXIT 20D";
      double chNow  = (live.dir < 0) ? ExHi[last] : ExLo[last];
      if(chNow != EMPTY_VALUE && chNow > 0)
         PutText("LIVE_CH", time[last], chNow,
                 chName + " " + DoubleToString(chNow, _Digits), live.dir != 0 ? DirColor(live.dir) : CLR_EXIT, ANCHOR_LEFT);
      if(live.dir != 0)
         PutText("LIVE_SL", time[last], live.stop[live.units - 1],
                 "STOP 2N " + DoubleToString(live.stop[live.units - 1], _Digits), DirColor(live.dir), ANCHOR_LEFT);
      else
         ObjectDelete(0, LBL_PREFIX + "LIVE_SL");
   }
   LayoutLiveLabels();

   double n = NBuf[last - 1];
   string side = live.dir > 0 ? "LONG" : (live.dir < 0 ? "SHORT" : "FLAT");
   string info = StringFormat("Turtle S%d | %s %d Unit | N=%s | 1 Unit=%.2f lot | Lbl=%d",
                              (int)InpSystem, side, live.units,
                              DoubleToString(n, _Digits), TurtleUnitLots(_Symbol, live.dir != 0 ? live.n : n,
                                             AccountInfoDouble(ACCOUNT_EQUITY), InpRiskPercent), g_createdLabels);
   info += "\nTrình tự khớp: " + g_m1Status;
   if(InpExecutionMode == EXECUTION_MODE_HISTORICAL)
      info += "\nHISTORICAL visualization: OHLC-only, không xác nhận fill";
   if(live.dir != 0)
      info += " | STP=" + DoubleToString(live.stop[live.units - 1], _Digits);
   if(_Period != PERIOD_D1)
      info += "\nLưu ý: luật gốc dùng khung D1";
   Comment(info);

   // Mỗi trạng thái chỉ cảnh báo một lần trong một nến
   string key = side + IntegerToString(live.units);
   if(time[last] != g_alertBar)
   {
      g_alertBar = time[last];
      g_alerted  = "|";
   }
   if(InpAlerts && !first && key != g_lastKey && StringFind(g_alerted, "|" + key + "|") < 0)
   {
      Alert(_Symbol, ": Turtle ", side, " ", live.units, " Unit | ",
            g_barReason, " | M1: ", g_m1Status);
      g_alerted += key + "|";
   }
   g_lastKey = key;

   return rates_total;
}
//+------------------------------------------------------------------+