#ifndef TURTLE_ENGINE_TURTLE_ENGINE_MQH
#define TURTLE_ENGINE_TURTLE_ENGINE_MQH

#include <Turtle\Domain\TurtleRules.mqh>
#include <Turtle\Domain\TurtleState.mqh>
#include <Turtle\Domain\ExecutionTypes.mqh>
#include <Turtle\Engine\ExecutionResolver.mqh>
#include <Turtle\Engine\TurtleHistoricalReplay.mqh>
#include <Turtle\Engine\TurtleM1Replay.mqh>
#include <Turtle\Engine\PositionManager.mqh>

bool TurtleM1MatchesPrimaryBar(const MqlRates &m1[], int count,
                               double barOpen, double barHigh,
                               double barLow, double barClose,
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

bool TurtleReplayHistoricalPublic(State &s, const TurtleParams &p,
                                  int i, double n,
                                  const double &o[], const double &h[],
                                  const double &l[], const double &c[],
                                  TurtleBar &b, ExecutionResult &result)
{
   ExecutionResultInitialize(result);
   TurtleExecutionEvidenceSet(
      result.evidence, AMBIGUOUS, PRIMARY_OHLC,
      INSUFFICIENT_EVIDENCE, 0, 0);
   result.policy = CONSERVATIVE_BACKTEST;

   TurtleHistoricalReplayStep(s, p, i, n, o, h, l, c, b);
   result.stateChanged = false;
   result.trace =
      "HISTORICAL PRIMARY_OHLC visualization; fill sequence not verified";
   return true;
}

bool TurtleReplayM1Public(State &s, const TurtleParams &p,
                          int i, double n,
                          const double &h[], const double &l[],
                          const MqlRates &m1[], TurtleBar &b,
                          ExecutionResult &result)
{
   return TurtleM1ReplayApply(
      s, p, i, n, h, l, m1, b, result);
}

void TurtleRecordBrokerExecutionPublic(
   ExecutionResult &result,
   ENUM_EXECUTION_EVENT_TYPE eventType,
   int direction,
   int unitIndex,
   double level,
   double fillPrice,
   datetime timestamp,
   ENUM_EXECUTION_EVIDENCE_SOURCE source,
   const ExecutionStateSnapshot &before,
   const ExecutionStateSnapshot &after,
   const string trace)
{
   ExecutionResultInitialize(result);
   TurtleExecutionEvidenceSet(
      result.evidence, VERIFIED, source,
      EXECUTION_REASON_NONE, 0, timestamp);
   result.policy = BROKER_CONFIRMED;
   result.stateChanged =
      TurtleExecutionStateChanged(before, after);
   result.trace = trace;
   TurtleExecutionAppendEvent(
      result, eventType, direction, unitIndex,
      level, fillPrice, timestamp, before, after);
}

#endif
