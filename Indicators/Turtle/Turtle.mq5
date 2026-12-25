//+------------------------------------------------------------------+
//| Turtle indicator - thin indicator adapter                         |
//+------------------------------------------------------------------+
#property version "1.91"
#property indicator_chart_window
#property indicator_buffers 13
#property indicator_plots 13

#property indicator_label1 "Entry High"
#property indicator_type1 DRAW_LINE
#property indicator_color1 C'41,98,255'
#property indicator_style1 STYLE_SOLID
#property indicator_width1 1
#property indicator_label2 "Entry Low"
#property indicator_type2 DRAW_LINE
#property indicator_color2 C'41,98,255'
#property indicator_style2 STYLE_SOLID
#property indicator_width2 1
#property indicator_label3 "Exit High"
#property indicator_type3 DRAW_LINE
#property indicator_color3 C'255,152,0'
#property indicator_style3 STYLE_DOT
#property indicator_width3 1
#property indicator_label4 "Exit Low"
#property indicator_type4 DRAW_LINE
#property indicator_color4 C'255,152,0'
#property indicator_style4 STYLE_DOT
#property indicator_width4 1
#property indicator_label5 "Stop 2N"
#property indicator_type5 DRAW_LINE
#property indicator_color5 C'233,30,99'
#property indicator_style5 STYLE_DASH
#property indicator_width5 1
#property indicator_label6 "Buy"
#property indicator_type6 DRAW_ARROW
#property indicator_color6 C'38,166,154'
#property indicator_width6 2
#property indicator_label7 "Sell"
#property indicator_type7 DRAW_ARROW
#property indicator_color7 C'239,83,80'
#property indicator_width7 2
#property indicator_label8 "Add Buy"
#property indicator_type8 DRAW_ARROW
#property indicator_color8 C'38,166,154'
#property indicator_width8 2
#property indicator_label9 "Add Sell"
#property indicator_type9 DRAW_ARROW
#property indicator_color9 C'239,83,80'
#property indicator_width9 2
#property indicator_label10 "Exit/Stop"
#property indicator_type10 DRAW_ARROW
#property indicator_color10 C'255,152,0'
#property indicator_width10 2
#property indicator_label11 "N"
#property indicator_type11 DRAW_NONE
#property indicator_label12 "Exit/Stop 2"
#property indicator_type12 DRAW_ARROW
#property indicator_color12 C'255,152,0'
#property indicator_width12 2
#property indicator_label13 "Entry Mid"
#property indicator_type13 DRAW_LINE
#property indicator_color13 C'180,180,180'
#property indicator_style13 STYLE_SOLID
#property indicator_width13 1

#include <Turtle\Engine\TurtleEngine.mqh>
#include <Turtle\Risk\UnitSizing.mqh>
#include <Turtle\Indicators\Donchian.mqh>
#include <Turtle\Indicators\TurtleN.mqh>
#include <Turtle\Adapter\IndicatorRenderer.mqh>
#include <Turtle\Adapter\IndicatorReplay.mqh>

input ENUM_TURTLE_EXECUTION_MODE InpExecutionMode =
   EXECUTION_MODE_PRESENT;
input ENUM_TURTLE InpSystem = SYSTEM_1;
input double InpRiskPercent = 1.0;
input bool InpAlerts = true;
input bool InpShowLabels = true;
input bool InpShowAddLabels = true;
input bool InpAllowSameBarReversal = true;
input int InpLabelLookback = 300;
input bool InpStrictEntryBar = true;
input int InpFontSize = 8;
input int InpLabelGapPx = 6;
input int InpM1RetrySeconds = 2;
input int InpReplayLookbackDays = 55;

double EnHi[], EnLo[], ExHi[], ExLo[], StopLine[];
double BuyA[], SellA[], AddBuyA[], AddSellA[], ExitA[], NBuf[], Exit2A[];
double EntryMid[];

State g_state;
TurtleParams g_params;
TurtleIndicatorReplayContext g_replayContext;
int g_next = 1;
int g_replayStartIndex = 1;
datetime g_m1RetryTime = 0;
string g_m1Status = "Chưa xác minh";
string g_barReason = "Chưa có sự kiện";
string g_lastM1Issue = "";
string g_lastKey = "";
string g_alerted = "";
datetime g_alertBar = 0;

void OnChartEvent(const int id,
                  const long &lparam,
                  const double &dparam,
                  const string &sparam)
{
   if(id != CHARTEVENT_CHART_CHANGE) return;
   TurtleIndicatorLayoutLabels(
      InpShowLabels, InpFontSize, InpLabelGapPx);
   TurtleIndicatorLayoutLiveLabels(
      InpShowLabels, InpFontSize, InpLabelGapPx);
   ChartRedraw();
}

int OnInit()
{
   g_params.system = InpSystem;
   g_params.allowSameBarReversal = InpAllowSameBarReversal;
   g_params.strictEntryBar = InpStrictEntryBar;
   g_params.tick =
      SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   g_params.executionPolicy = CONSERVATIVE_BACKTEST;
   g_params.executionMode = InpExecutionMode;

   SetIndexBuffer(0, EnHi);
   SetIndexBuffer(1, EnLo);
   SetIndexBuffer(2, ExHi);
   SetIndexBuffer(3, ExLo);
   SetIndexBuffer(4, StopLine);
   SetIndexBuffer(5, BuyA);
   SetIndexBuffer(6, SellA);
   SetIndexBuffer(7, AddBuyA);
   SetIndexBuffer(8, AddSellA);
   SetIndexBuffer(9, ExitA);
   SetIndexBuffer(10, NBuf);
   SetIndexBuffer(11, Exit2A);
   SetIndexBuffer(12, EntryMid);
   TurtleIndicatorConfigurePlots();

   IndicatorSetString(
      INDICATOR_SHORTNAME,
      "Turtle S" + IntegerToString((int)InpSystem) + " v1.91");
   int retrySeconds =
      InpM1RetrySeconds < 1 ? 1 : InpM1RetrySeconds;
   if(!EventSetTimer(retrySeconds))
      PrintFormat("Turtle: failed to start M1 retry timer (error=%d)",
                  GetLastError());
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   EventKillTimer();
   TurtleIndicatorClearLabels();
   Comment("");
}

void OnTimer()
{
   if(TurtleReplayIsHistorical(g_replayContext)) return;
   if(g_m1RetryTime <= 0) return;

   MqlRates retryM1[];
   ArraySetAsSeries(retryM1, false);
   datetime retryEnd =
      g_m1RetryTime +
      (PeriodSeconds(_Period) > 0
       ? PeriodSeconds(_Period) - 1
       : 86400);
   int copied = CopyRates(
      _Symbol, PERIOD_M1,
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

void ReportM1Issue()
{
   if(g_lastM1Issue == g_m1Status) return;
   string message =
      _Symbol + ": Turtle M1 replay bị chặn | " + g_m1Status;
   Print(message);
   if(InpAlerts) Alert(message);
   g_lastM1Issue = g_m1Status;
}

int OnCalculate(const int rates_total,
                const int prev_calculated,
                const datetime &time[],
                const double &open[],
                const double &high[],
                const double &low[],
                const double &close[],
                const long &tick_volume[],
                const long &volume[],
                const int &spread[])
{
   if(rates_total < FAILSAFE + 2) return 0;
   ArraySetAsSeries(time, false);
   ArraySetAsSeries(open, false);
   ArraySetAsSeries(high, false);
   ArraySetAsSeries(low, false);
   ArraySetAsSeries(close, false);

   bool first = prev_calculated == 0;
   if(first)
   {
      TurtleIndicatorClearLabels();
      ZeroMemory(g_state);
      TurtleReplayInitialize(
         g_replayContext, g_params, time,
         rates_total, InpReplayLookbackDays);
      g_replayStartIndex =
         g_replayContext.replayStartIndex;
      g_next = g_replayContext.nextIndex;
      g_m1Status = g_replayContext.status;
      g_barReason = "Chưa có sự kiện";
      g_lastM1Issue = "";
      g_m1RetryTime = 0;
      NBuf[0] = EMPTY_VALUE;
   }

   for(int i = 1; i < rates_total - 1; i++)
      NBuf[i] = TurtleN(
         i, i > N_PERIOD ? NBuf[i - 1] : 0.0,
         high, low, close);

   if(first)
   {
      for(int i = 1; i < g_replayStartIndex; i++)
         TurtleIndicatorReplayDisplayOnly(
            i, high, low, close, g_params,
            EnHi, EnLo, ExHi, ExLo, StopLine,
            BuyA, SellA, AddBuyA, AddSellA,
            ExitA, Exit2A, NBuf, EntryMid);
   }

   int before = g_turtleIndicatorLabelCount;
   while(g_next < rates_total - 1)
   {
      bool stepped =
         TurtleReplayIsHistorical(g_replayContext)
         ? TurtleIndicatorReplayHistorical(
              g_state, g_params, g_next, rates_total,
              time, open, high, low, close,
              EnHi, EnLo, ExHi, ExLo, StopLine,
              BuyA, SellA, AddBuyA, AddSellA,
              ExitA, Exit2A, NBuf, EntryMid,
              g_m1Status, g_barReason,
              InpShowLabels, InpShowAddLabels)
         : TurtleIndicatorReplayPresent(
              g_state, g_params, g_next, rates_total,
              time, open, high, low, close,
              EnHi, EnLo, ExHi, ExLo, StopLine,
              BuyA, SellA, AddBuyA, AddSellA,
              ExitA, Exit2A, NBuf, EntryMid,
              g_m1RetryTime, g_m1Status, g_barReason,
              InpShowLabels, InpShowAddLabels,
              InpLabelLookback);
      if(!stepped) break;
      g_next++;
   }

   if(first || g_turtleIndicatorLabelCount != before)
      TurtleIndicatorLayoutLabels(
         InpShowLabels, InpFontSize, InpLabelGapPx);

   if(g_next < rates_total - 1)
   {
      for(int i = g_next; i < rates_total - 1; i++)
         TurtleIndicatorReplayDisplayOnly(
            i, high, low, close, g_params,
            EnHi, EnLo, ExHi, ExLo, StopLine,
            BuyA, SellA, AddBuyA, AddSellA,
            ExitA, Exit2A, NBuf, EntryMid);
      TurtleIndicatorReplayDisplayOnly(
         rates_total - 1, high, low, close, g_params,
         EnHi, EnLo, ExHi, ExLo, StopLine,
         BuyA, SellA, AddBuyA, AddSellA,
         ExitA, Exit2A, NBuf, EntryMid);
      ReportM1Issue();
      Comment("Turtle | Replay dừng: ", g_m1Status,
              "\nChỉ hiển thị kênh/N; không tạo state hoặc tín hiệu mới.");
      return rates_total;
   }

   int last = rates_total - 1;
   State live = g_state;
   bool currentProcessed =
      TurtleReplayIsHistorical(g_replayContext)
      ? TurtleIndicatorReplayHistorical(
           live, g_params, last, rates_total,
           time, open, high, low, close,
           EnHi, EnLo, ExHi, ExLo, StopLine,
           BuyA, SellA, AddBuyA, AddSellA,
           ExitA, Exit2A, NBuf, EntryMid,
           g_m1Status, g_barReason,
           InpShowLabels, InpShowAddLabels)
      : TurtleIndicatorReplayPresent(
           live, g_params, last, rates_total,
           time, open, high, low, close,
           EnHi, EnLo, ExHi, ExLo, StopLine,
           BuyA, SellA, AddBuyA, AddSellA,
           ExitA, Exit2A, NBuf, EntryMid,
           g_m1RetryTime, g_m1Status, g_barReason,
           InpShowLabels, InpShowAddLabels,
           InpLabelLookback);
   if(!currentProcessed)
   {
      ReportM1Issue();
      Comment("Turtle | Trạng thái lịch sử đã xác minh; nến hiện tại chưa được xử lý: ",
              g_m1Status);
      return rates_total;
   }

   if(InpShowLabels)
   {
      string channelName =
         InpSystem == SYSTEM_1 ? "EXIT 10D" : "EXIT 20D";
      double channelPrice =
         live.dir < 0 ? ExHi[last] : ExLo[last];
      if(channelPrice != EMPTY_VALUE && channelPrice > 0)
         TurtleIndicatorPutText(
            "LIVE_CH", time[last], channelPrice,
            channelName + " " +
            DoubleToString(channelPrice, _Digits),
            live.dir != 0
            ? TurtleIndicatorDirColor(live.dir)
            : TURTLE_CLR_EXIT,
            ANCHOR_LEFT, InpShowLabels, InpFontSize);
      if(live.dir != 0)
         TurtleIndicatorPutText(
            "LIVE_SL", time[last],
            live.stop[live.units - 1],
            "STOP 2N " +
            DoubleToString(live.stop[live.units - 1], _Digits),
            TurtleIndicatorDirColor(live.dir),
            ANCHOR_LEFT, InpShowLabels, InpFontSize);
      else
         ObjectDelete(0, TURTLE_LABEL_PREFIX + "LIVE_SL");
   }
   TurtleIndicatorLayoutLiveLabels(
      InpShowLabels, InpFontSize, InpLabelGapPx);

   double n = NBuf[last - 1];
   string side =
      live.dir > 0 ? "LONG" :
      (live.dir < 0 ? "SHORT" : "FLAT");
   string info = StringFormat(
      "Turtle S%d | %s %d Unit | N=%s | 1 Unit=%.2f lot | Lbl=%d",
      (int)InpSystem, side, live.units,
      DoubleToString(n, _Digits),
      TurtleUnitLots(
         _Symbol, live.dir != 0 ? live.n : n,
         AccountInfoDouble(ACCOUNT_EQUITY),
         InpRiskPercent),
      g_turtleIndicatorCreatedLabels);
   info += "\nTrình tự khớp: " + g_m1Status;
   if(TurtleReplayIsHistorical(g_replayContext))
      info += "\nHISTORICAL visualization: OHLC-only, không xác nhận fill";
   if(live.dir != 0)
      info += " | STP=" +
              DoubleToString(live.stop[live.units - 1], _Digits);
   if(_Period != PERIOD_D1)
      info += "\nLưu ý: luật gốc dùng khung D1";
   Comment(info);

   string key = side + IntegerToString(live.units);
   if(time[last] != g_alertBar)
   {
      g_alertBar = time[last];
      g_alerted = "|";
   }
   if(InpAlerts &&
      !first &&
      key != g_lastKey &&
      StringFind(g_alerted, "|" + key + "|") < 0)
   {
      Alert(_Symbol, ": Turtle ", side, " ", live.units,
            " Unit | ", g_barReason,
            " | M1: ", g_m1Status);
      g_alerted += key + "|";
   }
   g_lastKey = key;
   return rates_total;
}
