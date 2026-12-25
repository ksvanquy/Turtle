//+------------------------------------------------------------------+
//| TurtleEA - live execution adapter for the shared Turtle engine  |
//+------------------------------------------------------------------+
#property version   "1.00"
#property strict

#include <Trade\Trade.mqh>
#include <Turtle\Engine\TurtleEngine.mqh>
#include <Turtle\Risk\UnitSizing.mqh>

input bool        InpEnableTrading          = false;       // Must be enabled to send new orders
input ENUM_TURTLE InpSystem                 = SYSTEM_1;    // Turtle system
input double      InpRiskPercent            = 1.0;         // Equity risk at 2N stop per Unit
input bool        InpAllowSameBarReversal   = true;        // Allow opposite entry after exit
input bool        InpStrictEntryBar         = true;        // Keep shared System 1 virtual rule
input ulong       InpMagicNumber            = 20261224;    // EA-owned positions
input ulong       InpDeviationPoints        = 20;          // Maximum order deviation
input int         InpWarmupBars              = 500;         // History used to seed System 1 filter

CTrade g_trade;
State g_state;
ENUM_ACCOUNT_MARGIN_MODE g_marginMode;

double g_unitLots = 0.0;
ulong  g_tickets[4];
int    g_unitIds[4];
int    g_nextUnitId = 1;

ENUM_TIMEFRAMES g_timeframe;
datetime g_primaryBar = 0;
int g_fsArmedDir = 0;
datetime g_fsBar = 0;
double g_entryHigh = 0.0;
double g_entryLow = 0.0;
double g_exitHigh = 0.0;
double g_exitLow = 0.0;
double g_failsafeHigh = 0.0;
double g_failsafeLow = 0.0;
double g_n = 0.0;

double g_previousBid = 0.0;
double g_previousAsk = 0.0;
bool g_havePreviousQuote = false;
bool g_ready = false;
bool g_halted = false;
string g_lastStopBlock = "";

bool IsTesterRun()
{
   return MQLInfoInteger(MQL_TESTER) || MQLInfoInteger(MQL_OPTIMIZATION);
}

string StateKey(const string field)
{
   string identity = _Symbol + "|" + AccountInfoString(ACCOUNT_SERVER) + "|" +
                     StringFormat("%I64d", AccountInfoInteger(ACCOUNT_LOGIN));
   uint hash = 2166136261;
   for(int i = 0; i < StringLen(identity); i++)
   {
      hash ^= (uint)StringGetCharacter(identity, i);
      hash *= 16777619;
   }
   return StringFormat("TurtleEA.%d.%d.%d.%I64u.%s",
                       (int)hash, (int)g_timeframe, (int)InpSystem,
                       InpMagicNumber, field);
}

bool WriteStateValue(const string field, double value)
{
   if(GlobalVariableSet(StateKey(field), value) == 0)
   {
      PrintFormat("TurtleEA: failed to persist %s (error %d)", field, GetLastError());
      return false;
   }
   if(g_state.units > 0)
   {
      if(g_state.n <= 0.0 || g_unitLots <= 0.0 || g_state.lastFill <= 0.0 ||
         g_nextUnitId < 2 || g_nextUnitId > MAX_UNITS + 1)
      {
         Print("TurtleEA: invalid saved Unit sizing/fill data");
         return false;
      }
      for(int i = 0; i < g_state.units; i++)
      {
         if(g_state.stop[i] <= 0.0 || g_unitIds[i] <= 0 ||
            g_unitIds[i] >= g_nextUnitId)
         {
            PrintFormat("TurtleEA: invalid saved stop/Unit id at slot %d", i);
            return false;
         }
         for(int j = i + 1; j < g_state.units; j++)
            if(g_unitIds[i] == g_unitIds[j])
            {
               Print("TurtleEA: duplicate saved Unit id");
               return false;
            }
      }
   }
   if((g_state.dir != 0 && g_state.dir != 1 && g_state.dir != -1) ||
      (g_fsArmedDir != 0 && g_fsArmedDir != 1 && g_fsArmedDir != -1) ||
      (g_state.virt.active && g_state.virt.dir != 1 && g_state.virt.dir != -1))
   {
      Print("TurtleEA: invalid saved direction");
      return false;
   }
   return true;
}

bool ReadStateValue(const string field, double &value)
{
   if(!GlobalVariableCheck(StateKey(field))) return false;
   value = GlobalVariableGet(StateKey(field));
   return true;
}

bool SaveState()
{
   if(IsTesterRun()) return true;
   if(!WriteStateValue("version", 0))
   {
      g_halted = true;
      return false;
   }
   bool ok = true;
   ok = WriteStateValue("dir", g_state.dir) && ok;
   ok = WriteStateValue("units", g_state.units) && ok;
   ok = WriteStateValue("reduced", g_state.reduced ? 1 : 0) && ok;
   ok = WriteStateValue("failsafe", g_state.isFailsafe ? 1 : 0) && ok;
   ok = WriteStateValue("n", g_state.n) && ok;
   ok = WriteStateValue("lastfill", g_state.lastFill) && ok;
   ok = WriteStateValue("unitlots", g_unitLots) && ok;
   ok = WriteStateValue("nextid", g_nextUnitId) && ok;
   ok = WriteStateValue("fsdir", g_fsArmedDir) && ok;
   ok = WriteStateValue("fsbar", (double)g_fsBar) && ok;
   ok = WriteStateValue("vactive", g_state.virt.active ? 1 : 0) && ok;
   ok = WriteStateValue("vdir", g_state.virt.dir) && ok;
   ok = WriteStateValue("ventry", g_state.virt.entry) && ok;
   ok = WriteStateValue("vstop", g_state.virt.stop) && ok;
   ok = WriteStateValue("vwin", g_state.virt.lastWin ? 1 : 0) && ok;
   ok = WriteStateValue("vhist", g_state.virt.hasHistory ? 1 : 0) && ok;
   for(int i = 0; i < 4; i++)
   {
      ok = WriteStateValue("stop" + IntegerToString(i), g_state.stop[i]) && ok;
      ok = WriteStateValue("unitid" + IntegerToString(i), g_unitIds[i]) && ok;
   }
   if(ok)
   {
      ok = WriteStateValue("version", 1);
      if(ok) GlobalVariablesFlush();
   }
   if(!ok) g_halted = true;
   return ok;
}

bool LoadState(bool &exists)
{
   if(IsTesterRun())
   {
      exists = false;
      return true;
   }
   exists = GlobalVariableCheck(StateKey("version"));
   if(!exists) return true;

   double value = 0.0;
   if(!ReadStateValue("version", value) || value != 1)
   {
      Print("TurtleEA: unsupported or incomplete saved state; refusing to trade");
      return false;
   }
   if(!ReadStateValue("dir", value))
   {
      Print("TurtleEA: incomplete saved state at dir");
      return false;
   }
   g_state.dir = (int)value;
   if(!ReadStateValue("units", value))
   {
      Print("TurtleEA: incomplete saved state at units");
      return false;
   }
   g_state.units = (int)value;
   if(!ReadStateValue("reduced", value))
   {
      Print("TurtleEA: incomplete saved state at reduced");
      return false;
   }
   g_state.reduced = value != 0.0;
   if(!ReadStateValue("failsafe", value))
   {
      Print("TurtleEA: incomplete saved state at failsafe");
      return false;
   }
   g_state.isFailsafe = value != 0.0;
   if(!ReadStateValue("n", g_state.n) ||
      !ReadStateValue("lastfill", g_state.lastFill) ||
      !ReadStateValue("unitlots", g_unitLots))
   {
      Print("TurtleEA: incomplete saved numeric state");
      return false;
   }
   if(!ReadStateValue("nextid", value))
   {
      Print("TurtleEA: incomplete saved state at nextid");
      return false;
   }
   g_nextUnitId = (int)value;
   if(!ReadStateValue("fsdir", value))
   {
      Print("TurtleEA: incomplete saved state at fsdir");
      return false;
   }
   g_fsArmedDir = (int)value;
   if(!ReadStateValue("fsbar", value))
   {
      Print("TurtleEA: incomplete saved state at fsbar");
      return false;
   }
   g_fsBar = (datetime)value;
   if(!ReadStateValue("vactive", value))
   {
      Print("TurtleEA: incomplete saved state at vactive");
      return false;
   }
   g_state.virt.active = value != 0.0;
   if(!ReadStateValue("vdir", value))
   {
      Print("TurtleEA: incomplete saved state at vdir");
      return false;
   }
   g_state.virt.dir = (int)value;
   if(!ReadStateValue("ventry", g_state.virt.entry) ||
      !ReadStateValue("vstop", g_state.virt.stop))
   {
      Print("TurtleEA: incomplete saved virtual trade state");
      return false;
   }
   if(!ReadStateValue("vwin", value))
   {
      Print("TurtleEA: incomplete saved state at vwin");
      return false;
   }
   g_state.virt.lastWin = value != 0.0;
   if(!ReadStateValue("vhist", value))
   {
      Print("TurtleEA: incomplete saved state at vhist");
      return false;
   }
   g_state.virt.hasHistory = value != 0.0;
   for(int i = 0; i < 4; i++)
   {
      if(!ReadStateValue("stop" + IntegerToString(i), g_state.stop[i]) ||
         !ReadStateValue("unitid" + IntegerToString(i), value))
      {
         PrintFormat("TurtleEA: incomplete saved state for Unit slot %d", i);
         return false;
      }
      g_unitIds[i] = (int)value;
   }

   if(g_state.units < 0 || g_state.units > MAX_UNITS ||
      (g_state.units == 0 && g_state.dir != 0) ||
      (g_state.units > 0 && g_state.dir == 0))
   {
      Print("TurtleEA: invalid saved position state; refusing to trade");
      return false;
   }
   return true;
}

void ClearPositionState()
{
   g_state.dir = 0;
   g_state.units = 0;
   g_state.reduced = false;
   g_state.isFailsafe = false;
   g_state.n = 0.0;
   g_state.lastFill = 0.0;
   g_unitLots = 0.0;
   g_nextUnitId = 1;
   for(int i = 0; i < 4; i++)
   {
      g_state.stop[i] = 0.0;
      g_unitIds[i] = 0;
      g_tickets[i] = 0;
   }
}

double NormalizeStop(double price, int direction)
{
   double tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(tickSize <= 0.0) return 0.0;
   double units = price / tickSize;
   double rounded = direction > 0 ? MathCeil(units - 1e-10) : MathFloor(units + 1e-10);
   return NormalizeDouble(rounded * tickSize, _Digits);
}

bool TradeSucceeded(const string action, bool requestSucceeded)
{
   uint code = g_trade.ResultRetcode();
   if(requestSucceeded &&
      (code == TRADE_RETCODE_DONE || code == TRADE_RETCODE_NO_CHANGES))
      return true;
   PrintFormat("TurtleEA: %s failed: %u %s",
               action, code, g_trade.ResultRetcodeDescription());
   if(code == TRADE_RETCODE_DONE_PARTIAL || code == TRADE_RETCODE_PLACED)
      g_halted = true;
   return false;
}

bool BrokerFillConfirmed(double fill, const string action)
{
   uint code = g_trade.ResultRetcode();
   if(fill <= 0.0)
   {
      PrintFormat("TurtleEA: %s accepted without a confirmed fill price",
                  action);
      ExecutionResult unavailable;
      ExecutionResultInitialize(unavailable);
      TurtleExecutionEvidenceSet(unavailable.evidence,
                                 UNAVAILABLE,
                                 BROKER_FILL,
                                 BROKER_FILL_UNKNOWN,
                                 iTime(_Symbol, g_timeframe, 0),
                                 TimeCurrent());
      unavailable.policy = BROKER_CONFIRMED;
      unavailable.trace = action + " fill price unavailable";
      return false;
   }
   if(code != TRADE_RETCODE_DONE && code != TRADE_RETCODE_NO_CHANGES)
   {
      PrintFormat("TurtleEA: %s fill not confirmed: %u %s",
                  action, code, g_trade.ResultRetcodeDescription());
      ExecutionResult unavailable;
      ExecutionResultInitialize(unavailable);
      ENUM_EXECUTION_UNAVAILABLE_REASON reason =
         (code == TRADE_RETCODE_DONE_PARTIAL ||
          code == TRADE_RETCODE_PLACED)
         ? BROKER_CONFIRMATION_PENDING
         : INSUFFICIENT_EVIDENCE;
      TurtleExecutionEvidenceSet(unavailable.evidence,
                                 UNAVAILABLE,
                                 BROKER_FILL,
                                 reason,
                                 iTime(_Symbol, g_timeframe, 0),
                                 TimeCurrent());
      unavailable.policy = BROKER_CONFIRMED;
      unavailable.trace = action + " broker confirmation unavailable";
      return false;
   }
   return true;
}

void RecordBrokerExecution(ENUM_EXECUTION_EVENT_TYPE eventType,
                           int direction,
                           int unitIndex,
                           double level,
                           double fill,
                           const ExecutionStateSnapshot &before,
                           const ExecutionStateSnapshot &after,
                           ENUM_EXECUTION_EVIDENCE_SOURCE source,
                           const string trace)
{
   ExecutionResult result;
   ExecutionResultInitialize(result);
   TurtleExecutionEvidenceSet(result.evidence, VERIFIED, source,
                              EXECUTION_REASON_NONE,
                              iTime(_Symbol, g_timeframe, 0),
                              TimeCurrent());
   result.policy = BROKER_CONFIRMED;
   result.stateChanged =
      TurtleExecutionStateChanged(before, after);
   TurtleExecutionAppendEvent(result, eventType, direction, unitIndex,
                              level, fill, TimeCurrent(), before, after);
   result.trace = trace;
   if(source == BROKER_FILL)
   {
      PrintFormat("TurtleEA execution evidence: %s | %s | %s | deal=%I64u order=%I64u",
                  ExecutionEvidenceStatusToString(result.evidence.status),
                  ExecutionEvidenceSourceToString(source),
                  result.trace,
                  g_trade.ResultDeal(),
                  g_trade.ResultOrder());
   }
   else
   {
      PrintFormat("TurtleEA execution evidence: %s | %s | %s",
                  ExecutionEvidenceStatusToString(result.evidence.status),
                  ExecutionEvidenceSourceToString(source),
                  result.trace);
   }
}

bool HasAnyPositionOnSymbol()
{
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0 || PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
      return true;
   }
   return false;
}

int UnitIdFromComment(const string comment)
{
   int marker = StringFind(comment, "TEA-U");
   if(marker < 0) return 0;
   string suffix = StringSubstr(comment, marker + 5);
   return (int)StringToInteger(suffix);
}

bool FindHedgingUnit(int unitId, ulong &ticket, double &volume, int &direction)
{
   ticket = 0;
   volume = 0.0;
   direction = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong candidate = PositionGetTicket(i);
      if(candidate == 0 || PositionGetString(POSITION_SYMBOL) != _Symbol ||
         (ulong)PositionGetInteger(POSITION_MAGIC) != InpMagicNumber)
         continue;
      if(UnitIdFromComment(PositionGetString(POSITION_COMMENT)) != unitId) continue;
      ticket = candidate;
      volume = PositionGetDouble(POSITION_VOLUME);
      direction = PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? 1 : -1;
      return true;
   }
   return false;
}

bool IsStopReached(int direction, double stop, const MqlTick &tick)
{
   return direction > 0 ? tick.bid <= stop : tick.ask >= stop;
}

bool MinimumStopDistance(double &minimumDistance)
{
   long stopsLevel = 0;
   long freezeLevel = 0;
   if(!SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL, stopsLevel) ||
      !SymbolInfoInteger(_Symbol, SYMBOL_TRADE_FREEZE_LEVEL, freezeLevel))
   {
      PrintFormat("TurtleEA: failed to read broker stop/freeze levels (error %d)",
                  GetLastError());
      return false;
   }

   double tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   double levelDistance = MathMax((double)stopsLevel, (double)freezeLevel) * _Point;
   double executionBuffer = MathMax(tickSize, (double)InpDeviationPoints * _Point);
   minimumDistance = levelDistance + executionBuffer;
   return true;
}

bool CanPlaceStop(int direction, double stop, const MqlTick &tick, const string action)
{
   double distance = direction > 0 ? tick.bid - stop : stop - tick.ask;
   double minimumDistance = 0.0;
   if(!MinimumStopDistance(minimumDistance))
      return false;
   if(distance > minimumDistance)
   {
      g_lastStopBlock = "";
      return true;
   }

   string key = StringFormat("%s:%d:%.8f:%.8f", action, direction, stop, minimumDistance);
   if(key != g_lastStopBlock)
   {
      PrintFormat("TurtleEA: %s rejected before order: SL distance %.5f is not greater "
                  "than broker minimum %.5f (stops/freeze level plus execution buffer)",
                  action, distance, minimumDistance);
      g_lastStopBlock = key;
   }
   return false;
}

double ProtectiveStop()
{
   double result = g_state.stop[0];
   for(int i = 1; i < g_state.units; i++)
   {
      if(g_state.dir > 0) result = MathMax(result, g_state.stop[i]);
      else                result = MathMin(result, g_state.stop[i]);
   }
   return result;
}

bool ApplyStops()
{
   if(g_state.units <= 0) return true;
   MqlTick tick;
   if(!SymbolInfoTick(_Symbol, tick))
   {
      PrintFormat("TurtleEA: failed to read quote while validating stops (error %d)",
                  GetLastError());
      return false;
   }
   double tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);

   if(g_marginMode != ACCOUNT_MARGIN_MODE_RETAIL_HEDGING)
   {
      if(!PositionSelect(_Symbol)) return false;
      double stop = ProtectiveStop();
      double currentStop = PositionGetDouble(POSITION_SL);
      if(currentStop > 0.0 && MathAbs(currentStop - stop) < tickSize * 0.5)
         return true;
      if(!CanPlaceStop(g_state.dir, stop, tick, "modify position stop"))
         return false;
      bool sent = g_trade.PositionModify(_Symbol, stop, 0.0);
      return TradeSucceeded("modify netting stop", sent);
   }

   for(int i = 0; i < g_state.units; i++)
   {
      ulong ticket = 0;
      double volume = 0.0;
      int direction = 0;
      if(!FindHedgingUnit(g_unitIds[i], ticket, volume, direction))
      {
         PrintFormat("TurtleEA: cannot find hedging Unit %d while setting stop", g_unitIds[i]);
         return false;
      }
      g_tickets[i] = ticket;
      if(direction != g_state.dir)
      {
         PrintFormat("TurtleEA: direction mismatch on hedging Unit %d", g_unitIds[i]);
         return false;
      }
      double stop = g_state.stop[i];
      double currentStop = PositionGetDouble(POSITION_SL);
      if(currentStop > 0.0 && MathAbs(currentStop - stop) < tickSize * 0.5)
         continue;
      if(!CanPlaceStop(direction, stop, tick, "modify hedging stop"))
         return false;
      bool sent = g_trade.PositionModify(ticket, g_state.stop[i], 0.0);
      if(!TradeSucceeded("modify hedging stop", sent)) return false;
   }
   return true;
}

bool CloseHedgingTicket(ulong ticket, const string reason)
{
   bool sent = ticket != 0 && g_trade.PositionClose(ticket);
   return TradeSucceeded(reason, sent);
}

void Halt(const string reason)
{
   g_halted = true;
   Print("TurtleEA HALTED: ", reason);
   Alert(_Symbol, ": TurtleEA halted - ", reason);
}

bool RemoveUnitState(int slot)
{
   if(slot < 0 || slot >= g_state.units) return false;
   for(int i = slot; i < g_state.units - 1; i++)
   {
      g_state.stop[i] = g_state.stop[i + 1];
      g_unitIds[i] = g_unitIds[i + 1];
      g_tickets[i] = g_tickets[i + 1];
   }
   g_state.units--;
   g_state.reduced = true;
   if(g_state.units == 0) ClearPositionState();
   return SaveState();
}

bool CloseUnit(int slot, const string reason)
{
   if(slot < 0 || slot >= g_state.units) return false;
   ExecutionStateSnapshot beforeClose;
   ExecutionStateSnapshot afterClose;
   TurtleExecutionSnapshotCapture(g_state, beforeClose);
   if(g_marginMode != ACCOUNT_MARGIN_MODE_RETAIL_HEDGING)
   {
      Print("TurtleEA: Netting stop policy closes the entire aggregated position");
      return false;
   }
   if(!CloseHedgingTicket(g_tickets[slot], reason)) return false;
   double fill = g_trade.ResultPrice();
   if(!BrokerFillConfirmed(fill, reason))
      return false;
   if(!RemoveUnitState(slot)) return false;
   TurtleExecutionSnapshotCapture(g_state, afterClose);
   RecordBrokerExecution(StringFind(reason, "stop") >= 0
                            ? EXECUTION_STOP : EXECUTION_EXIT,
                         beforeClose.dir,
                         slot + 1,
                         beforeClose.stop[slot],
                         fill,
                         beforeClose, afterClose,
                         BROKER_FILL,
                         reason);
   return true;
}

bool CloseAllManaged(const string reason)
{
   ExecutionStateSnapshot beforeClose;
   ExecutionStateSnapshot afterClose;
   TurtleExecutionSnapshotCapture(g_state, beforeClose);
   bool ok = true;
   double closeFill = 0.0;
   if(g_marginMode == ACCOUNT_MARGIN_MODE_RETAIL_HEDGING)
   {
      for(int i = g_state.units - 1; i >= 0; i--)
      {
         if(!CloseHedgingTicket(g_tickets[i], reason))
         {
            ok = false;
            continue;
         }
         double fill = g_trade.ResultPrice();
         if(!BrokerFillConfirmed(fill, reason))
            ok = false;
         if(fill > 0.0)
            closeFill = fill;
      }
   }
   else if(PositionSelect(_Symbol))
   {
      bool sent = g_trade.PositionClose(_Symbol);
      if(!TradeSucceeded(reason, sent))
         ok = false;
      else
      {
         closeFill = g_trade.ResultPrice();
         if(!BrokerFillConfirmed(closeFill, reason))
            ok = false;
      }
   }
   if(!ok)
   {
      Halt("could not close all EA positions after " + reason);
      return false;
   }
   ClearPositionState();
   bool saved = SaveState();
   if(saved)
   {
      TurtleExecutionSnapshotCapture(g_state, afterClose);
      ENUM_EXECUTION_EVIDENCE_SOURCE closeSource =
         closeFill > 0.0 ? BROKER_FILL : BROKER_STATE;
      RecordBrokerExecution(StringFind(reason, "stop") >= 0
                               ? EXECUTION_STOP : EXECUTION_EXIT,
                            beforeClose.dir,
                            beforeClose.units,
                            beforeClose.stop[0],
                            closeFill,
                            beforeClose, afterClose,
                            closeSource,
                            reason);
   }
   return saved;
}

void EmergencyClose(const string reason)
{
   Halt(reason);
   if(g_state.units > 0)
      CloseAllManaged("emergency exit after " + reason);
   g_halted = true;
}

bool ReconcilePositions(const MqlTick &tick)
{
   bool hasAny = HasAnyPositionOnSymbol();
   if(g_state.units == 0)
   {
      if(hasAny)
      {
         Halt("position exists on this symbol while saved state is FLAT; refusing to adopt it");
         return false;
      }
      return true;
   }

   if(g_marginMode != ACCOUNT_MARGIN_MODE_RETAIL_HEDGING)
   {
      if(!PositionSelect(_Symbol))
      {
         if(IsStopReached(g_state.dir, ProtectiveStop(), tick))
         {
            Print("TurtleEA: netting position was closed by its protective stop while offline");
            ExecutionStateSnapshot beforeReconcile;
            ExecutionStateSnapshot afterReconcile;
            TurtleExecutionSnapshotCapture(g_state, beforeReconcile);
            int reconcileDirection = g_state.dir;
            double reconcileStop = ProtectiveStop();
            ClearPositionState();
            bool saved = SaveState();
            if(saved)
            {
               TurtleExecutionSnapshotCapture(g_state, afterReconcile);
               RecordBrokerExecution(EXECUTION_STOP,
                                    reconcileDirection,
                                    beforeReconcile.units,
                                    reconcileStop,
                                    reconcileStop,
                                    beforeReconcile, afterReconcile,
                                    BROKER_STATE,
                                    "offline netting stop reconcile");
            }
            return saved;
         }
         Halt("saved netting position is missing or was closed outside the EA");
         return false;
      }
      if((ulong)PositionGetInteger(POSITION_MAGIC) != InpMagicNumber ||
         (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? 1 : -1) != g_state.dir ||
         MathAbs(PositionGetDouble(POSITION_VOLUME) - g_unitLots * g_state.units) >
            SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP) * 0.51)
      {
         Halt("netting position does not match the saved EA state");
         return false;
      }
      return true;
   }

   for(int i = 0; i < PositionsTotal(); i++)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket != 0 && PositionGetString(POSITION_SYMBOL) == _Symbol &&
         (ulong)PositionGetInteger(POSITION_MAGIC) != InpMagicNumber)
      {
         Halt("another position shares this symbol; refusing to mix exposure");
         return false;
      }
   }

   for(int slot = g_state.units - 1; slot >= 0; slot--)
   {
      ulong ticket = 0;
      double volume = 0.0;
      int direction = 0;
      if(!FindHedgingUnit(g_unitIds[slot], ticket, volume, direction))
      {
         if(!IsStopReached(g_state.dir, g_state.stop[slot], tick))
         {
            Halt("hedging Unit is missing without its saved stop being reached");
            return false;
         }
         PrintFormat("TurtleEA: Unit %d stop was executed by broker", g_unitIds[slot]);
         ExecutionStateSnapshot beforeReconcile;
         ExecutionStateSnapshot afterReconcile;
         TurtleExecutionSnapshotCapture(g_state, beforeReconcile);
         int reconcileDirection = g_state.dir;
         double reconcileStop = g_state.stop[slot];
         int reconcileUnitId = g_unitIds[slot];
         if(!RemoveUnitState(slot)) return false;
         TurtleExecutionSnapshotCapture(g_state, afterReconcile);
         RecordBrokerExecution(EXECUTION_STOP,
                              reconcileDirection,
                              reconcileUnitId,
                              reconcileStop,
                              reconcileStop,
                              beforeReconcile, afterReconcile,
                              BROKER_STATE,
                              "offline hedging stop reconcile");
         continue;
      }
      if(direction != g_state.dir ||
         MathAbs(volume - g_unitLots) > SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP) * 0.51)
      {
         Halt("hedging Unit volume or direction does not match saved state");
         return false;
      }
      g_tickets[slot] = ticket;
   }

   int matched = 0;
   for(int i = 0; i < PositionsTotal(); i++)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket != 0 && PositionGetString(POSITION_SYMBOL) == _Symbol &&
         (ulong)PositionGetInteger(POSITION_MAGIC) == InpMagicNumber)
         matched++;
   }
   if(matched != g_state.units)
   {
      Halt("number of hedging positions does not match saved Unit count");
      return false;
   }
   return true;
}

bool UpdateMarketLevels()
{
   int requested = MathMax(InpWarmupBars, 128);
   MqlRates rates[];
   ArraySetAsSeries(rates, false);
   int count = CopyRates(_Symbol, g_timeframe, 1, requested, rates);
   if(count < FAILSAFE + N_PERIOD + 2)
   {
      PrintFormat("TurtleEA: insufficient %s history (CopyRates=%d)",
                  EnumToString(g_timeframe), count);
      return false;
   }

   double high[], low[], close[], nValues[];
   ArrayResize(high, count);
   ArrayResize(low, count);
   ArrayResize(close, count);
   ArrayResize(nValues, count);
   for(int i = 0; i < count; i++)
   {
      high[i] = rates[i].high;
      low[i] = rates[i].low;
      close[i] = rates[i].close;
      nValues[i] = TurtleN(i, i > N_PERIOD ? nValues[i - 1] : 0.0,
                           high, low, close);
   }

   g_n = nValues[count - 1];
   if(g_n == EMPTY_VALUE || g_n <= 0.0) return false;
   g_entryHigh = HH(high, count, TurtleEntryLen(InpSystem));
   g_entryLow = LL(low, count, TurtleEntryLen(InpSystem));
   g_exitHigh = HH(high, count, TurtleExitLen(InpSystem));
   g_exitLow = LL(low, count, TurtleExitLen(InpSystem));
   g_failsafeHigh = HH(high, count, FAILSAFE);
   g_failsafeLow = LL(low, count, FAILSAFE);
   g_primaryBar = iTime(_Symbol, g_timeframe, 0);
   return g_primaryBar != 0;
}

bool WarmupVirtualState()
{
   if(InpSystem != SYSTEM_1) return true;

   MqlRates rates[];
   ArraySetAsSeries(rates, false);
   int count = CopyRates(_Symbol, g_timeframe, 1, MathMax(InpWarmupBars, 128), rates);
   if(count < FAILSAFE + N_PERIOD + 2)
   {
      Print("TurtleEA: insufficient history to seed System 1 virtual filter");
      return false;
   }

   double high[], low[], close[], nValues[];
   ArrayResize(high, count);
   ArrayResize(low, count);
   ArrayResize(close, count);
   ArrayResize(nValues, count);
   for(int i = 0; i < count; i++)
   {
      high[i] = rates[i].high;
      low[i] = rates[i].low;
      close[i] = rates[i].close;
      nValues[i] = TurtleN(i, i > N_PERIOD ? nValues[i - 1] : 0.0,
                           high, low, close);
   }

   State historyState;
   ZeroMemory(historyState);
   TurtleParams params;
   params.system = SYSTEM_1;
   params.allowSameBarReversal = false;
   params.strictEntryBar = InpStrictEntryBar;
   params.tick = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   params.executionPolicy = BROKER_CONFIRMED;
   int processed = 0;

   for(int i = FAILSAFE; i < count; i++)
   {
      if(nValues[i] == EMPTY_VALUE || nValues[i] <= 0.0) continue;
      double enHi = HH(high, i, TurtleEntryLen(SYSTEM_1));
      double enLo = LL(low, i, TurtleEntryLen(SYSTEM_1));
      bool possibleBreakout = rates[i].high > enHi || rates[i].low < enLo;
      if(!historyState.virt.active && !possibleBreakout) continue;

      datetime endTime = i + 1 < count ? rates[i + 1].time - 1
                                      : iTime(_Symbol, g_timeframe, 0) - 1;
      MqlRates m1[];
      ArraySetAsSeries(m1, false);
      ResetLastError();
      int m1Count = CopyRates(_Symbol, PERIOD_M1, rates[i].time, endTime, m1);
      if(m1Count <= 0)
      {
         PrintFormat("TurtleEA: missing M1 history at %s (error %d)",
                     TimeToString(rates[i].time, TIME_DATE | TIME_MINUTES), GetLastError());
         return false;
      }
      double tolerance = MathMax(_Point, params.tick) * 0.5;
      if(!TurtleM1MatchesPrimaryBar(m1, m1Count, rates[i].open, rates[i].high,
                                    rates[i].low, rates[i].close, tolerance))
      {
         PrintFormat("TurtleEA: M1 OHLC mismatch at %s",
                     TimeToString(rates[i].time, TIME_DATE | TIME_MINUTES));
         return false;
      }

      int breakout = 0;
      int breakoutIndex = -1;
      double breakoutPrice = 0.0;
      for(int k = 0; k < m1Count; k++)
      {
         bool up = m1[k].high > enHi;
         bool down = m1[k].low < enLo;
         if(up && down) break;
         if(up)
         {
            breakout = 1;
            breakoutIndex = k;
            breakoutPrice = MathMax(m1[k].open, enHi + params.tick);
            break;
         }
         if(down)
         {
            breakout = -1;
            breakoutIndex = k;
            breakoutPrice = MathMin(m1[k].open, enLo - params.tick);
            break;
         }
      }

      UpdateVirtualM1(historyState.virt, params, breakout, breakoutIndex,
                      breakoutPrice,
                      HH(high, i, TurtleExitLen(SYSTEM_1)),
                      LL(low, i, TurtleExitLen(SYSTEM_1)),
                      nValues[i], m1);
      processed++;
   }

   g_state.virt = historyState.virt;
   PrintFormat("TurtleEA: seeded System 1 virtual filter from %d relevant bars", processed);
   return true;
}

bool SaveOnStartupState(bool hasSavedState)
{
   bool hasAny = HasAnyPositionOnSymbol();
   if(!hasSavedState)
   {
      if(hasAny)
      {
         Print("TurtleEA: positions already exist on this symbol; refusing to adopt without saved state");
         return false;
      }
      ClearPositionState();
      if(!WarmupVirtualState()) return false;
      return SaveState();
   }

   if(g_state.units == 0 && hasAny)
   {
      Print("TurtleEA: saved state is FLAT but a position exists on this symbol");
      return false;
   }
   MqlTick tick;
   if(!SymbolInfoTick(_Symbol, tick)) return false;
   return ReconcilePositions(tick);
}

bool OpenEntry(int direction, bool failsafe)
{
   ExecutionStateSnapshot beforeEntry;
   ExecutionStateSnapshot afterEntry;
   TurtleExecutionSnapshotCapture(g_state, beforeEntry);

   if(!InpEnableTrading)
   {
      PrintFormat("TurtleEA signal only (trading disabled): %s%s",
                  direction > 0 ? "BUY" : "SELL", failsafe ? " FS55" : "");
      return false;
   }

   double lots = TurtleUnitLots(_Symbol, g_n, AccountInfoDouble(ACCOUNT_EQUITY),
                                InpRiskPercent);
   if(lots <= 0.0)
   {
      Print("TurtleEA: Unit size is zero or invalid; entry rejected");
      return false;
   }

   MqlTick tick;
   if(!SymbolInfoTick(_Symbol, tick)) return false;
   double requestedPrice = direction > 0 ? tick.ask : tick.bid;
   double initialStop = NormalizeStop(requestedPrice - direction * 2.0 * g_n, direction);
   if(!CanPlaceStop(direction, initialStop, tick, "entry"))
      return false;

   int unitId = 1;
   string comment = "TEA-U" + IntegerToString(unitId);
   bool sent = direction > 0
               ? g_trade.Buy(lots, _Symbol, 0.0, initialStop, 0.0, comment)
               : g_trade.Sell(lots, _Symbol, 0.0, initialStop, 0.0, comment);
   if(!TradeSucceeded(direction > 0 ? "BUY entry" : "SELL entry", sent))
      return false;

   double fill = g_trade.ResultPrice();
   if(!BrokerFillConfirmed(fill, direction > 0 ? "BUY entry" : "SELL entry"))
   {
      Halt("entry was accepted without a valid fill price");
      return false;
   }
   g_state.dir = direction;
   g_state.units = 1;
   g_state.reduced = false;
   g_state.isFailsafe = failsafe;
   g_state.n = g_n;
   g_state.lastFill = fill;
   g_state.stop[0] = NormalizeStop(fill - direction * 2.0 * g_state.n, direction);
   g_unitLots = lots;
   g_unitIds[0] = unitId;
   g_nextUnitId = 2;
   if(g_marginMode == ACCOUNT_MARGIN_MODE_RETAIL_HEDGING)
   {
      double volume = 0.0;
      int actualDirection = 0;
      if(!FindHedgingUnit(unitId, g_tickets[0], volume, actualDirection))
      {
         Halt("entry filled but its hedging position could not be located");
         return false;
      }
   }
   TurtleExecutionSnapshotCapture(g_state, afterEntry);
   RecordBrokerExecution(EXECUTION_ENTRY, direction, 1,
                         initialStop, fill,
                         beforeEntry, afterEntry,
                         BROKER_FILL,
                         "entry broker fill confirmed");
   if(!SaveState())
   {
      EmergencyClose("could not persist state after entry");
      return false;
   }
   if(!ApplyStops())
   {
      EmergencyClose("could not set protective stop after entry");
      return false;
   }
   PrintFormat("TurtleEA: %s %s Unit 1 at %.*f, SL %.*f, %.2f lots",
               direction > 0 ? "BUY" : "SELL", failsafe ? "FS55" : "Entry",
               _Digits, fill, _Digits, g_state.stop[0], lots);
   return true;
}

bool AddUnit()
{
   ExecutionStateSnapshot beforeAdd;
   ExecutionStateSnapshot afterAdd;
   TurtleExecutionSnapshotCapture(g_state, beforeAdd);

   if(!InpEnableTrading || g_state.units <= 0 || g_state.units >= MAX_UNITS ||
      g_state.reduced) return false;

   MqlTick tick;
   if(!SymbolInfoTick(_Symbol, tick)) return false;
   double requestedPrice = g_state.dir > 0 ? tick.ask : tick.bid;
   double initialStop = NormalizeStop(requestedPrice - g_state.dir * 2.0 * g_state.n,
                                      g_state.dir);
   for(int i = 0; i < g_state.units; i++)
   {
      double nextStop = NormalizeStop(g_state.stop[i] +
                                      g_state.dir * 0.5 * g_state.n, g_state.dir);
      if(!CanPlaceStop(g_state.dir, nextStop, tick, "add Unit"))
         return false;
   }
   if(!CanPlaceStop(g_state.dir, initialStop, tick, "add Unit"))
      return false;

   int unitId = g_nextUnitId;
   string comment = "TEA-U" + IntegerToString(unitId);
   bool sent = g_state.dir > 0
               ? g_trade.Buy(g_unitLots, _Symbol, 0.0, initialStop, 0.0, comment)
               : g_trade.Sell(g_unitLots, _Symbol, 0.0, initialStop, 0.0, comment);
   if(!TradeSucceeded("add Unit", sent)) return false;

   double fill = g_trade.ResultPrice();
   if(!BrokerFillConfirmed(fill, "add Unit"))
   {
      Halt("add was accepted without a valid fill price");
      return false;
   }
   for(int i = 0; i < g_state.units; i++)
      g_state.stop[i] = NormalizeStop(g_state.stop[i] + g_state.dir * 0.5 * g_state.n,
                                      g_state.dir);
   g_state.stop[g_state.units] =
      NormalizeStop(fill - g_state.dir * 2.0 * g_state.n, g_state.dir);
   g_state.lastFill = fill;
   g_unitIds[g_state.units] = unitId;
   g_state.units++;
   g_nextUnitId++;
   if(g_marginMode == ACCOUNT_MARGIN_MODE_RETAIL_HEDGING)
   {
      double volume = 0.0;
      int actualDirection = 0;
      if(!FindHedgingUnit(unitId, g_tickets[g_state.units - 1], volume, actualDirection))
      {
         EmergencyClose("add filled but its hedging position could not be located");
         return false;
      }
   }
   TurtleExecutionSnapshotCapture(g_state, afterAdd);
   RecordBrokerExecution(EXECUTION_ADD, g_state.dir, g_state.units,
                         fill, fill,
                         beforeAdd, afterAdd,
                         BROKER_FILL,
                         "add Unit broker fill confirmed");
   if(!SaveState())
   {
      EmergencyClose("could not persist state after add");
      return false;
   }
   if(!ApplyStops())
   {
      EmergencyClose("could not update protective stops after add");
      return false;
   }
   PrintFormat("TurtleEA: added Unit %d at %.*f; stop %.*f",
               g_state.units, _Digits, fill, _Digits, g_state.stop[g_state.units - 1]);
   return true;
}

bool CrossedLevel(int direction, double level, const MqlTick &tick)
{
   if(direction > 0)
      return g_previousAsk < level && tick.ask >= level;
   return g_previousBid > level && tick.bid <= level;
}

bool StartVirtual(int direction, double breakoutPrice)
{
   if(InpSystem != SYSTEM_1 || g_state.virt.active) return false;
   g_state.virt.active = true;
   g_state.virt.dir = direction;
   g_state.virt.entry = breakoutPrice;
   g_state.virt.stop = breakoutPrice - direction * 2.0 * g_n;
   return true;
}

bool ProcessEntrySignal(const MqlTick &tick, int heldDirection, bool exitedThisTick)
{
   int breakoutDirection = 0;
   double tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   bool up = CrossedLevel(1, g_entryHigh + tickSize, tick);
   bool down = CrossedLevel(-1, g_entryLow - tickSize, tick);
   if(up != down) breakoutDirection = up ? 1 : -1;

   if(breakoutDirection != 0)
   {
      bool skipSystem1 = InpSystem == SYSTEM_1 &&
                         g_state.virt.hasHistory && g_state.virt.lastWin;
      double virtualPrice = breakoutDirection > 0
                            ? MathMax(tick.ask, g_entryHigh + tickSize)
                            : MathMin(tick.bid, g_entryLow - tickSize);
      if(StartVirtual(breakoutDirection, virtualPrice) && !SaveState()) return false;

      if(skipSystem1)
      {
         g_fsArmedDir = breakoutDirection;
         g_fsBar = g_primaryBar;
         if(!SaveState()) return false;
      }
      else
      {
         if(g_fsArmedDir != 0)
         {
            g_fsArmedDir = 0;
            if(!SaveState()) return false;
         }
         if(g_state.dir == 0 &&
            (!exitedThisTick || (InpAllowSameBarReversal &&
                                 breakoutDirection != heldDirection)))
            return OpenEntry(breakoutDirection, false);
      }
   }

   if(InpSystem == SYSTEM_1 && g_fsArmedDir != 0 &&
      g_fsBar == g_primaryBar && g_state.dir == 0)
   {
      double tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
      double fsLevel = g_fsArmedDir > 0 ? g_failsafeHigh + tickSize
                                        : g_failsafeLow - tickSize;
      if(CrossedLevel(g_fsArmedDir, fsLevel, tick) &&
         (!exitedThisTick || (InpAllowSameBarReversal &&
                              g_fsArmedDir != heldDirection)))
         return OpenEntry(g_fsArmedDir, true);
   }
   return false;
}

void ProcessTick(const MqlTick &tick)
{
   if(g_halted || !g_ready) return;
   datetime currentBar = iTime(_Symbol, g_timeframe, 0);
   if(currentBar == 0) return;
   if(currentBar != g_primaryBar)
   {
      if(!UpdateMarketLevels())
      {
         Halt("cannot refresh primary-timeframe channels/N");
         return;
      }
      if(g_fsBar != g_primaryBar) g_fsArmedDir = 0;
      if(!SaveState()) return;
   }

   if(!g_havePreviousQuote)
   {
      g_previousBid = tick.bid;
      g_previousAsk = tick.ask;
      g_havePreviousQuote = true;
      return;
   }
   int heldDirection = g_state.dir;
   int unitsBeforeSync = g_state.units;
   if(!ReconcilePositions(tick)) return;
   bool exitedThisTick = unitsBeforeSync > 0 && g_state.units == 0;

   bool changed = InpSystem == SYSTEM_1 &&
                  UpdateVirtualTick(g_state.virt, g_exitHigh, g_exitLow,
                                    tick.bid, tick.ask);
   if(changed)
   {
      PrintFormat("TurtleEA: System 1 virtual trade closed (%s)",
                  g_state.virt.lastWin ? "win; next 20D breakout filtered"
                                       : "loss; next 20D breakout allowed");
      if(!SaveState()) return;
   }

   if(g_state.units > 0)
   {
      double channel = g_state.dir > 0 ? g_exitLow : g_exitHigh;
      bool channelHit = g_state.dir > 0 ? tick.bid < channel : tick.ask > channel;
      bool anyStopHit = false;
      double protective = ProtectiveStop();
      for(int i = 0; i < g_state.units; i++)
         if(IsStopReached(g_state.dir, g_state.stop[i], tick)) anyStopHit = true;
      bool byStop = anyStopHit &&
                    (!channelHit || g_state.dir * (protective - channel) >= 0);

      if(byStop)
      {
         if(g_marginMode != ACCOUNT_MARGIN_MODE_RETAIL_HEDGING)
         {
            exitedThisTick = CloseAllManaged("netting protective stop");
         }
         else
         {
            for(int i = g_state.units - 1; i >= 0; i--)
            {
               if(IsStopReached(g_state.dir, g_state.stop[i], tick))
               {
                  if(!CloseUnit(i, "hedging Unit stop"))
                  {
                     Halt("failed to close a stopped hedging Unit");
                     return;
                  }
                  if(g_halted) return;
               }
            }
            if(g_state.units == 0) exitedThisTick = true;
            else if(channelHit)
               exitedThisTick = CloseAllManaged("exit channel after partial stop");
            else if(!ApplyStops())
            {
               EmergencyClose("could not restore protective stops after partial exit");
               return;
            }
            else if(!SaveState())
            {
               EmergencyClose("could not persist remaining hedging Units after stop");
               return;
            }
         }
      }
      else if(channelHit)
      {
         exitedThisTick = CloseAllManaged("exit channel");
      }
   }
   if(g_halted) return;

   if(InpEnableTrading && g_state.units > 0 && !g_state.reduced &&
      g_state.units < MAX_UNITS)
   {
      double addLevel = g_state.lastFill + g_state.dir * 0.5 * g_state.n;
      bool addReached = g_state.dir > 0 ? tick.ask >= addLevel : tick.bid <= addLevel;
      if(addReached && !AddUnit() && g_halted) return;
   }

   ProcessEntrySignal(tick, heldDirection, exitedThisTick);
   g_previousBid = tick.bid;
   g_previousAsk = tick.ask;
}

int OnInit()
{
   if(InpRiskPercent <= 0.0 || InpRiskPercent > 100.0 ||
      InpMagicNumber == 0 || InpWarmupBars < FAILSAFE + N_PERIOD + 2 ||
      (InpSystem != SYSTEM_1 && InpSystem != SYSTEM_2))
   {
      Print("TurtleEA: invalid system, risk percent, magic number, or warmup history");
      return INIT_PARAMETERS_INCORRECT;
   }
   if(SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE) <= 0.0)
   {
      Print("TurtleEA: symbol has invalid tick size");
      return INIT_FAILED;
   }
   g_timeframe = (ENUM_TIMEFRAMES)_Period;
   g_marginMode = (ENUM_ACCOUNT_MARGIN_MODE)AccountInfoInteger(ACCOUNT_MARGIN_MODE);
   if(g_marginMode != ACCOUNT_MARGIN_MODE_RETAIL_HEDGING &&
      g_marginMode != ACCOUNT_MARGIN_MODE_RETAIL_NETTING &&
      g_marginMode != ACCOUNT_MARGIN_MODE_EXCHANGE)
   {
      Print("TurtleEA: unsupported account margin mode");
      return INIT_FAILED;
   }

   ZeroMemory(g_state);
   ArrayInitialize(g_tickets, 0);
   ArrayInitialize(g_unitIds, 0);
   g_trade.SetExpertMagicNumber(InpMagicNumber);
   g_trade.SetDeviationInPoints(InpDeviationPoints);
   g_trade.SetTypeFillingBySymbol(_Symbol);
   g_trade.SetAsyncMode(false);

   bool hasSavedState = false;
   if(!LoadState(hasSavedState))
      return INIT_FAILED;
   if(!UpdateMarketLevels())
      return INIT_FAILED;
   if(!SaveOnStartupState(hasSavedState))
      return INIT_FAILED;
   if(g_fsArmedDir != 0 && g_fsBar != g_primaryBar)
   {
      g_fsArmedDir = 0;
      g_fsBar = 0;
      if(!SaveState()) return INIT_FAILED;
   }

   if(g_state.units > 0 && !ApplyStops())
   {
      EmergencyClose("failed to restore protective stops at startup");
      return INIT_FAILED;
   }
   if(!IsTesterRun() && !EventSetTimer(86400))
   {
      PrintFormat("TurtleEA: failed to start daily state-persistence timer (error %d)",
                  GetLastError());
      return INIT_FAILED;
   }
   g_ready = true;
   PrintFormat("TurtleEA ready: %s, %s, %d Unit(s), trading %s",
               _Symbol, EnumToString(g_timeframe), g_state.units,
               InpEnableTrading ? "enabled" : "disabled");
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   EventKillTimer();
   if(g_ready) SaveState();
}

void OnTimer()
{
   if(g_ready && !SaveState())
      Halt("failed to refresh persistent state");
}

void OnTick()
{
   MqlTick tick;
   if(!SymbolInfoTick(_Symbol, tick)) return;
   ProcessTick(tick);
}
