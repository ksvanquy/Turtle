#ifndef TURTLE_BROKER_RECONCILE_MQH
#define TURTLE_BROKER_RECONCILE_MQH

enum ENUM_TURTLE_RECONCILE_RESULT
{
   TURTLE_RECONCILE_MATCH,
   TURTLE_RECONCILE_FLAT_CONFLICT,
   TURTLE_RECONCILE_NETTING_MISSING,
   TURTLE_RECONCILE_NETTING_MISMATCH,
   TURTLE_RECONCILE_HEDGING_FOREIGN_POSITION,
   TURTLE_RECONCILE_HEDGING_COUNT_MISMATCH,
   TURTLE_RECONCILE_UNIT_MISSING
};

bool TurtleReconcileFlatConflict(bool hasAnyPosition)
{
   return hasAnyPosition;
}

ENUM_TURTLE_RECONCILE_RESULT TurtleReconcileNettingPosition(
   const State &state,
   double unitLots,
   ulong magicNumber,
   double volumeStep)
{
   if(!PositionSelect(_Symbol))
      return TURTLE_RECONCILE_NETTING_MISSING;

   if((ulong)PositionGetInteger(POSITION_MAGIC) != magicNumber)
      return TURTLE_RECONCILE_NETTING_MISMATCH;

   int brokerDirection =
      PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? 1 : -1;
   if(brokerDirection != state.dir)
      return TURTLE_RECONCILE_NETTING_MISMATCH;

   double expectedVolume = unitLots * state.units;
   if(MathAbs(PositionGetDouble(POSITION_VOLUME) - expectedVolume) >
      volumeStep * 0.51)
      return TURTLE_RECONCILE_NETTING_MISMATCH;

   return TURTLE_RECONCILE_MATCH;
}

ENUM_TURTLE_RECONCILE_RESULT TurtleReconcileHedgingPositions(
   const State &state,
   const int &unitIds[],
   ulong magicNumber,
   double unitLots,
   double volumeStep)
{
   int foreignCount = 0;
   int matchedCount = 0;

   for(int i = 0; i < PositionsTotal(); i++)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0 ||
         PositionGetString(POSITION_SYMBOL) != _Symbol)
         continue;

      ulong positionMagic =
         (ulong)PositionGetInteger(POSITION_MAGIC);
      if(positionMagic != magicNumber)
      {
         foreignCount++;
         continue;
      }

      string comment = PositionGetString(POSITION_COMMENT);
      int marker = StringFind(comment, "TEA-U");
      int unitId = marker < 0
                   ? 0
                   : (int)StringToInteger(
                        StringSubstr(comment, marker + 5));
      bool managedUnit = false;
      for(int slot = 0; slot < state.units; slot++)
      {
         if(unitIds[slot] == unitId)
         {
            managedUnit = true;
            break;
         }
      }
      if(!managedUnit) continue;

      int brokerDirection =
         PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? 1 : -1;
      if(brokerDirection != state.dir ||
         MathAbs(PositionGetDouble(POSITION_VOLUME) - unitLots) >
            volumeStep * 0.51)
         return TURTLE_RECONCILE_NETTING_MISMATCH;

      matchedCount++;
   }

   if(foreignCount > 0)
      return TURTLE_RECONCILE_HEDGING_FOREIGN_POSITION;
   if(matchedCount != state.units)
      return TURTLE_RECONCILE_HEDGING_COUNT_MISMATCH;

   return TURTLE_RECONCILE_MATCH;
}

bool TurtleReconcileUnitMissingStopReached(int direction,
                                           double stop,
                                           const MqlTick &tick)
{
   return direction > 0
          ? tick.bid <= stop
          : tick.ask >= stop;
}

#endif
