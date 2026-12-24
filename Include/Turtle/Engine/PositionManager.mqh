#ifndef TURTLE_ENGINE_POSITION_MANAGER_MQH
#define TURTLE_ENGINE_POSITION_MANAGER_MQH

#include <Turtle\Domain\TurtleState.mqh>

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

#endif
