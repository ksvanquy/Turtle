#ifndef TURTLE_ENGINE_EXECUTION_EVENT_BUILDER_MQH
#define TURTLE_ENGINE_EXECUTION_EVENT_BUILDER_MQH

#include <Turtle\Domain\TurtleState.mqh>
#include <Turtle\Domain\ExecutionTypes.mqh>

void TurtleExecutionSnapshotCapture(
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

bool TurtleExecutionStateChanged(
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

void TurtleExecutionAppendEvent(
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

#endif
