#ifndef TURTLE_ADAPTER_INDICATOR_REPLAY_MQH
#define TURTLE_ADAPTER_INDICATOR_REPLAY_MQH

#include <Turtle\Engine\TurtleEngine.mqh>
#include <Turtle\Adapter\IndicatorRenderer.mqh>
#include <Turtle\Indicators\Donchian.mqh>
#include <Turtle\Indicators\TurtleN.mqh>

struct TurtleIndicatorReplayContext
{
   int nextIndex;
   int replayStartIndex;
   bool historical;
   string status;
   string barReason;
   datetime retryTime;
};

int TurtleReplayStartIndex(const datetime &time[],
                           int total,
                           int lookbackDays)
{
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

void TurtleReplayInitialize(TurtleIndicatorReplayContext &context,
                            TurtleParams &params,
                            const datetime &time[],
                            int total,
                            int lookbackDays)
{
   context.nextIndex = 1;
   context.replayStartIndex = 1;
   context.historical =
      params.executionMode == EXECUTION_MODE_HISTORICAL;
   context.status = "Đang tải dữ liệu M1";
   context.barReason = "Chưa có sự kiện";
   context.retryTime = 0;

   if(context.historical)
   {
      context.replayStartIndex = MathMax(1, FAILSAFE);
      context.nextIndex = context.replayStartIndex;
      context.status = "HISTORICAL | PRIMARY_OHLC-only";
   }
   else
   {
      context.replayStartIndex =
         TurtleReplayStartIndex(time, total, lookbackDays);
      context.nextIndex = context.replayStartIndex;
   }
}

bool TurtleReplayIsHistorical(
   const TurtleIndicatorReplayContext &context)
{
   return context.historical;
}

void TurtleIndicatorReplayAppendReason(string &reason,
                                      const string detail)
{
   if(StringLen(reason) > 0) reason += "; ";
   reason += detail;
}

void TurtleIndicatorReplaySetBarReason(
   const State &state,
   const TurtleBar &bar,
   ENUM_TURTLE system,
   string &barReason)
{
   string reason = "";
   if(state.dir == 0)
   {
      if(bar.exit2Dir != 0)
      {
         if(bar.exit2ByChannel)
            TurtleIndicatorReplayAppendReason(
               reason, system == SYSTEM_1
                       ? "FLAT do EXIT 10D sau đảo chiều"
                       : "FLAT do EXIT 20D sau đảo chiều");
         else
            TurtleIndicatorReplayAppendReason(
               reason, "FLAT do STOP 2N sau đảo chiều");
      }
      else if(bar.exitByStop)
         TurtleIndicatorReplayAppendReason(
            reason,
            "FLAT do " +
            TurtleIndicatorStopCode(bar.exitUnitsLeft));
      else if(bar.exitByChannel)
         TurtleIndicatorReplayAppendReason(
            reason, system == SYSTEM_1
                    ? "FLAT do EXIT 10D"
                    : "FLAT do EXIT 20D");
      else
         TurtleIndicatorReplayAppendReason(
            reason,
            "Không có Entry đủ điều kiện; replay M1 hoàn tất");
   }
   else
   {
      if(bar.exitByStop)
         TurtleIndicatorReplayAppendReason(
            reason,
            TurtleIndicatorStopCode(bar.exitUnitsLeft));
      if(bar.exitByChannel)
         TurtleIndicatorReplayAppendReason(
            reason, system == SYSTEM_1
                    ? "EXIT 10D"
                    : "EXIT 20D");
   }
   if(bar.entryDir != 0)
   {
      string entryReason =
         bar.entryDir > 0 ? "Entry LONG" : "Entry SHORT";
      if(bar.entryFailsafe) entryReason += " FS55";
      TurtleIndicatorReplayAppendReason(reason, entryReason);
   }
   if(bar.addDir != 0)
      TurtleIndicatorReplayAppendReason(
         reason, "Add " + IntegerToString(bar.addUnits) + "U");
   if(StringLen(reason) == 0)
      reason = "Không có sự kiện mới; giữ vị thế";
   barReason = reason;
}

void TurtleIndicatorReplayDisplayOnly(
   int i,
   const double &high[],
   const double &low[],
   const double &close[],
   const TurtleParams &params,
   double &enHi[], double &enLo[],
   double &exHi[], double &exLo[],
   double &stopLine[], double &buy[],
   double &sell[], double &addBuy[],
   double &addSell[], double &exit[],
   double &exit2[], double &n[], double &entryMid[])
{
   enHi[i] = enLo[i] = exHi[i] = exLo[i] = entryMid[i] = EMPTY_VALUE;
   buy[i] = sell[i] = addBuy[i] = addSell[i] = EMPTY_VALUE;
   exit[i] = exit2[i] = stopLine[i] = EMPTY_VALUE;
   n[i] = TurtleN(i, i > N_PERIOD ? n[i - 1] : 0.0,
                  high, low, close);
   if(i < FAILSAFE) return;
   enHi[i] = HH(high, i, TurtleEntryLen(params.system));
   enLo[i] = LL(low, i, TurtleEntryLen(params.system));
   entryMid[i] = MID(high, low, i, TurtleEntryLen(params.system));
   exHi[i] = HH(high, i, TurtleExitLen(params.system));
   exLo[i] = LL(low, i, TurtleExitLen(params.system));
}

bool TurtleIndicatorReplayPresent(
   State &state,
   TurtleParams &params,
   int i,
   int total,
   const datetime &time[],
   const double &open[],
   const double &high[],
   const double &low[],
   const double &close[],
   double &enHi[], double &enLo[],
   double &exHi[], double &exLo[],
   double &stopLine[], double &buy[],
   double &sell[], double &addBuy[],
   double &addSell[], double &exit[],
   double &exit2[], double &n[], double &entryMid[],
   datetime &retryTime,
   string &status,
   string &barReason,
   bool showLabels,
   bool showAddLabels,
   int labelLookback)
{
   enHi[i] = enLo[i] = exHi[i] = exLo[i] = entryMid[i] = EMPTY_VALUE;
   stopLine[i] = EMPTY_VALUE;
   buy[i] = sell[i] = addBuy[i] = addSell[i] = EMPTY_VALUE;
   exit[i] = exit2[i] = EMPTY_VALUE;
   n[i] = TurtleN(i, i > N_PERIOD ? n[i - 1] : 0.0,
                  high, low, close);
   if(i < FAILSAFE) return true;

   MqlRates m1[];
   ArraySetAsSeries(m1, false);
   datetime m1End =
      i < total - 1 ? time[i + 1] - 1 : TimeCurrent();
   ResetLastError();
   int copied =
      CopyRates(_Symbol, PERIOD_M1, time[i], m1End, m1);
   if(copied <= 0)
   {
      int error = GetLastError();
      retryTime = time[i];
      status = StringFormat(
         "Thiếu M1 tại %s (CopyRates=%d, lỗi=%d; tải/lấy history M1 và thử lại)",
         TimeToString(time[i], TIME_DATE | TIME_MINUTES),
         copied, error);
      enHi[i] = HH(high, i, TurtleEntryLen(params.system));
      enLo[i] = LL(low, i, TurtleEntryLen(params.system));
      entryMid[i] = MID(high, low, i, TurtleEntryLen(params.system));
      exHi[i] = HH(high, i, TurtleExitLen(params.system));
      exLo[i] = LL(low, i, TurtleExitLen(params.system));
      return false;
   }

   double tolerance =
      MathMax(_Point, params.tick) * 0.5;
   if(!TurtleM1MatchesPrimaryBar(
         m1, copied, open[i], high[i],
         low[i], close[i], tolerance))
   {
      retryTime = time[i];
      status = StringFormat(
         "OHLC M1 không khớp nến chính tại %s",
         TimeToString(time[i], TIME_DATE | TIME_MINUTES));
      enHi[i] = HH(high, i, TurtleEntryLen(params.system));
      enLo[i] = LL(low, i, TurtleEntryLen(params.system));
      entryMid[i] = MID(high, low, i, TurtleEntryLen(params.system));
      exHi[i] = HH(high, i, TurtleExitLen(params.system));
      exLo[i] = LL(low, i, TurtleExitLen(params.system));
      return false;
   }

   TurtleBar bar;
   ExecutionResult result;
   if(!TurtleReplayM1Public(
         state, params, i, n[i - 1],
         high, low, m1, bar, result))
   {
      retryTime = time[i];
      status = StringFormat(
         "Execution blocked: %s | %s | %s",
         ExecutionEvidenceStatusToString(result.evidence.status),
         ExecutionUnavailableReasonToString(
            result.evidence.unavailableReason),
         result.trace);
      enHi[i] = bar.enHi;
      enLo[i] = bar.enLo;
      entryMid[i] = bar.enHi > 0.0 && bar.enLo > 0.0
                    ? (bar.enHi + bar.enLo) * 0.5 : EMPTY_VALUE;
      exHi[i] = bar.exHi;
      exLo[i] = bar.exLo;
      if(bar.enHi == 0.0)
      {
         enHi[i] = HH(high, i, TurtleEntryLen(params.system));
         enLo[i] = LL(low, i, TurtleEntryLen(params.system));
         entryMid[i] = MID(high, low, i, TurtleEntryLen(params.system));
         exHi[i] = HH(high, i, TurtleExitLen(params.system));
         exLo[i] = LL(low, i, TurtleExitLen(params.system));
      }
      return false;
   }

   status = "Đã replay bằng M1";
   retryTime = 0;
   TurtleIndicatorReplaySetBarReason(
      state, bar, params.system, barReason);
   enHi[i] = bar.enHi;
   enLo[i] = bar.enLo;
   entryMid[i] = bar.enHi > 0.0 && bar.enLo > 0.0
                 ? (bar.enHi + bar.enLo) * 0.5 : EMPTY_VALUE;
   exHi[i] = bar.exHi;
   exLo[i] = bar.exLo;
   if(bar.entryDir > 0) buy[i] = bar.entryPx;
   else if(bar.entryDir < 0) sell[i] = bar.entryPx;
   if(bar.addDir > 0) addBuy[i] = bar.addPx;
   else if(bar.addDir < 0) addSell[i] = bar.addPx;
   if(bar.exitDir != 0) exit[i] = bar.exitPx;
   if(bar.exit2Dir != 0) exit2[i] = bar.exit2Px;
   if(state.dir != 0)
      stopLine[i] = state.stop[state.units - 1];

   bool inLookback =
      labelLookback <= 0 || i >= total - labelLookback;
   if(!showLabels || i >= total - 1 || !inLookback)
      return true;

   string id = IntegerToString(i);
   if(bar.exitDir != 0 && bar.exitPx > 0)
   {
      string label = "";
      if(bar.exitByStop)
         TurtleIndicatorAppendBarLabel(
            label,
            TurtleIndicatorStopCode(bar.exitUnitsLeft));
      if(bar.exitByChannel)
         TurtleIndicatorAppendBarLabel(
            label,
            params.system == SYSTEM_1 ? "EXIT 10D" : "EXIT 20D");
      TurtleIndicatorAddLabel(
         "EX_" + id, time[i], bar.exitPx,
         bar.exitDir < 0, label,
         TurtleIndicatorDirColor(bar.exitDir));
   }
   if(bar.exit2Dir != 0 && bar.exit2Px > 0)
   {
      string label =
         bar.exit2ByChannel
         ? (params.system == SYSTEM_1 ? "EXIT 10D" : "EXIT 20D")
         : TurtleIndicatorStopCode(bar.exit2UnitsLeft);
      TurtleIndicatorAddLabel(
         "EX2_" + id, time[i], bar.exit2Px,
         bar.exit2Dir < 0, label,
         TurtleIndicatorDirColor(bar.exit2Dir));
   }
   if(bar.entryDir != 0 && bar.entryPx > 0)
      TurtleIndicatorAddLabel(
         "EN_" + id, time[i], bar.entryPx,
         bar.entryDir > 0,
         TurtleIndicatorUnitCode(1, bar.entryFailsafe),
         TurtleIndicatorDirColor(bar.entryDir));
   if(showAddLabels &&
      bar.addDir != 0 &&
      bar.addPx > 0)
      TurtleIndicatorAddLabel(
         "ADD_" + id, time[i], bar.addPx,
         bar.addDir > 0,
         TurtleIndicatorUnitCode(bar.addUnits, false),
         TurtleIndicatorDirColor(bar.addDir));
   return true;
}

bool TurtleIndicatorReplayHistorical(
   State &state,
   TurtleParams &params,
   int i,
   int total,
   const datetime &time[],
   const double &open[],
   const double &high[],
   const double &low[],
   const double &close[],
   double &enHi[], double &enLo[],
   double &exHi[], double &exLo[],
   double &stopLine[], double &buy[],
   double &sell[], double &addBuy[],
   double &addSell[], double &exit[],
   double &exit2[], double &n[], double &entryMid[],
   string &status,
   string &barReason,
   bool showLabels,
   bool showAddLabels)
{
   enHi[i] = enLo[i] = exHi[i] = exLo[i] = entryMid[i] = EMPTY_VALUE;
   stopLine[i] = EMPTY_VALUE;
   buy[i] = sell[i] = addBuy[i] = addSell[i] = EMPTY_VALUE;
   exit[i] = exit2[i] = EMPTY_VALUE;
   n[i] = TurtleN(i, i > N_PERIOD ? n[i - 1] : 0.0,
                  high, low, close);
   if(i < FAILSAFE) return true;

   TurtleBar bar;
   ExecutionResult result;
   TurtleReplayHistoricalPublic(
      state, params, i, n[i - 1],
      open, high, low, close, bar, result);
   status =
      "HISTORICAL | PRIMARY_OHLC-only; fill not execution evidence";
   TurtleIndicatorReplaySetBarReason(
      state, bar, params.system, barReason);

   enHi[i] = bar.enHi;
   enLo[i] = bar.enLo;
   entryMid[i] = bar.enHi > 0.0 && bar.enLo > 0.0
                 ? (bar.enHi + bar.enLo) * 0.5 : EMPTY_VALUE;
   exHi[i] = bar.exHi;
   exLo[i] = bar.exLo;
   if(bar.entryDir > 0) buy[i] = bar.entryPx;
   else if(bar.entryDir < 0) sell[i] = bar.entryPx;
   if(bar.addDir > 0) addBuy[i] = bar.addPx;
   else if(bar.addDir < 0) addSell[i] = bar.addPx;
   if(bar.exitDir != 0) exit[i] = bar.exitPx;
   if(bar.exit2Dir != 0) exit2[i] = bar.exit2Px;
   if(state.dir != 0)
      stopLine[i] = state.stop[state.units - 1];

   if(showLabels)
   {
      string id = "H_" + IntegerToString(i);
      if(bar.exitDir != 0 && bar.exitPx > 0)
      {
         string label = "";
         if(bar.exitByStop)
            TurtleIndicatorAppendBarLabel(
               label,
               TurtleIndicatorStopCode(bar.exitUnitsLeft));
         if(bar.exitByChannel)
            TurtleIndicatorAppendBarLabel(
               label,
               params.system == SYSTEM_1 ? "EXIT 10D" : "EXIT 20D");
         TurtleIndicatorAddLabel(
            "EX_" + id, time[i], bar.exitPx,
            bar.exitDir < 0, label,
            TurtleIndicatorDirColor(bar.exitDir));
      }
      if(bar.entryDir != 0 && bar.entryPx > 0)
         TurtleIndicatorAddLabel(
            "EN_" + id, time[i], bar.entryPx,
            bar.entryDir > 0,
            TurtleIndicatorUnitCode(1, bar.entryFailsafe),
            TurtleIndicatorDirColor(bar.entryDir));
      if(showAddLabels &&
         bar.addDir != 0 &&
         bar.addPx > 0)
         TurtleIndicatorAddLabel(
            "ADD_" + id, time[i], bar.addPx,
            bar.addDir > 0,
            TurtleIndicatorUnitCode(bar.addUnits, false),
            TurtleIndicatorDirColor(bar.addDir));
   }
   return true;
}

#endif
