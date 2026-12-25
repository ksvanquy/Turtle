#ifndef TURTLE_ENGINE_M1_REPLAY_MQH
#define TURTLE_ENGINE_M1_REPLAY_MQH

#include <Turtle\Domain\ExecutionTypes.mqh>
#include <Turtle\Domain\TurtleRules.mqh>
#include <Turtle\Domain\TurtleState.mqh>
#include <Turtle\Engine\ExecutionResolver.mqh>
#include <Turtle\Engine\PositionManager.mqh>
#include <Turtle\Indicators\Donchian.mqh>

void TurtleM1ReplayStateSnapshot(
   const State &state,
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

bool TurtleM1ReplayStateChanged(
   const ExecutionStateSnapshot &before,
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

void TurtleM1ReplayAppendEvent(
   ExecutionResult &result,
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

bool TurtleM1ReplayApply(
   State &state,
   const TurtleParams &params,
   int i,
   double n,
   const double &high[],
   const double &low[],
   const MqlRates &m1[],
   TurtleBar &bar,
   ExecutionResult &result)
{
   ZeroMemory(bar);
   if(!TurtleResolveM1(
         state, params, i, n,
         high, low, m1,
         params.executionPolicy, result))
      return false;

   ExecutionStateSnapshot before;
   ExecutionStateSnapshot after;
   TurtleM1ReplayStateSnapshot(state, before);

   double entryHigh =
      HH(high, i, TurtleEntryLen(params.system));
   double entryLow =
      LL(low, i, TurtleEntryLen(params.system));
   double exitHigh =
      HH(high, i, TurtleExitLen(params.system));
   double exitLow =
      LL(low, i, TurtleExitLen(params.system));
   bar.enHi = entryHigh;
   bar.enLo = entryLow;
   bar.exHi = exitHigh;
   bar.exLo = exitLow;

   for(int k = 0; k < ArraySize(m1); k++)
   {
      if(state.dir != 0)
      {
         double channel =
            state.dir > 0 ? exitLow : exitHigh;
         bool channelHit =
            state.dir > 0
            ? m1[k].low < channel
            : m1[k].high > channel;
         while(state.units > 0)
         {
            double stop =
               state.stop[state.units - 1];
            bool stopHit =
               state.dir > 0
               ? m1[k].low <= stop
               : m1[k].high >= stop;
            if(!stopHit && !channelHit) break;

            bool byStop =
               stopHit &&
               (!channelHit ||
                state.dir * (stop - channel) >= 0);
            double level =
               byStop
               ? stop
               : channel - state.dir * params.tick;
            double price =
               state.dir > 0
               ? MathMin(m1[k].open, level)
               : MathMax(m1[k].open, level);
            int direction = state.dir;

            if(byStop)
            {
               TurtleRecordStop(state, bar, false);
            }
            else
            {
               state.units = 0;
               state.dir = 0;
               state.isFailsafe = false;
               bar.exitDir = direction;
               bar.exitPx = price;
               bar.exitUnitsLeft = 0;
               bar.exitByChannel = true;
            }
         }
      }

      if(state.dir == 0)
      {
         bool up = m1[k].high > entryHigh;
         bool down = m1[k].low < entryLow;
         if(up && down) continue;
         int direction =
            up == down ? 0 : (up ? 1 : -1);
         if(direction != 0)
         {
            double price =
               direction > 0
               ? MathMax(m1[k].open,
                         entryHigh + params.tick)
               : MathMin(m1[k].open,
                         entryLow - params.tick);
            state.dir = direction;
            state.units = 1;
            state.reduced = false;
            state.isFailsafe = false;
            state.n = n;
            state.lastFill = price;
            state.stop[0] =
               price - direction * 2.0 * state.n;
            bar.entryDir = direction;
            bar.entryPx = price;
         }
      }

      while(state.dir != 0 &&
            !state.reduced &&
            state.units < MAX_UNITS)
      {
         double level =
            state.lastFill +
            state.dir * 0.5 * state.n;
         if(!(state.dir > 0
              ? m1[k].high >= level
              : m1[k].low <= level))
            break;
         double price =
            state.dir > 0
            ? MathMax(m1[k].open, level)
            : MathMin(m1[k].open, level);
         for(int j = 0; j < state.units; j++)
            state.stop[j] +=
               state.dir * 0.5 * state.n;
         state.stop[state.units] =
            price - state.dir * 2.0 * state.n;
         state.lastFill = price;
         state.units++;
         bar.addDir = state.dir;
         bar.addPx = price;
         bar.addUnits = state.units;
      }
   }

   TurtleM1ReplayStateSnapshot(state, after);
   datetime timestamp = result.evidence.sourceTo;
   if(bar.entryDir != 0)
      TurtleM1ReplayAppendEvent(
         result, EXECUTION_ENTRY, bar.entryDir, 1,
         bar.entryPx, bar.entryPx, timestamp, before, after);
   if(bar.addDir != 0)
      TurtleM1ReplayAppendEvent(
         result, EXECUTION_ADD, bar.addDir, bar.addUnits,
         bar.addPx, bar.addPx, timestamp, before, after);
   if(bar.exitByStop)
      TurtleM1ReplayAppendEvent(
         result, EXECUTION_STOP, bar.exitDir, bar.exitUnitsLeft,
         bar.exitPx, bar.exitPx, timestamp, before, after);
   if(bar.exitByChannel)
      TurtleM1ReplayAppendEvent(
         result, EXECUTION_EXIT, bar.exitDir, bar.exitUnitsLeft,
         bar.exitPx, bar.exitPx, timestamp, before, after);

   result.stateChanged =
      TurtleM1ReplayStateChanged(before, after);
   result.trace = "Turtle M1 replay applied";
   return true;
}

#endif
