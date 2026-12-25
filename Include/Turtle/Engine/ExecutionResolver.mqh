#ifndef TURTLE_ENGINE_EXECUTION_RESOLVER_MQH
#define TURTLE_ENGINE_EXECUTION_RESOLVER_MQH

#include <Turtle\Domain\ExecutionTypes.mqh>
#include <Turtle\Domain\TurtleRules.mqh>
#include <Turtle\Domain\TurtleState.mqh>
#include <Turtle\Indicators\Donchian.mqh>

void TurtleExecutionEvidenceSet(ExecutionEvidence &evidence,
                                ENUM_EXECUTION_EVIDENCE_STATUS status,
                                ENUM_EXECUTION_EVIDENCE_SOURCE source,
                                ENUM_EXECUTION_UNAVAILABLE_REASON reason,
                                datetime sourceFrom,
                                datetime sourceTo)
{
   ExecutionEvidenceInitialize(evidence);
   evidence.status = status;
   evidence.source = source;
   evidence.unavailableReason = reason;
   evidence.sourceFrom = sourceFrom;
   evidence.sourceTo = sourceTo;
}

bool TurtleM1EvidenceValid(const MqlRates &m1[], int count,
                           double primaryHigh, double primaryLow,
                           ExecutionEvidence &evidence)
{
   if(count <= 0)
   {
      TurtleExecutionEvidenceSet(evidence, UNAVAILABLE, M1_OHLC,
                                 MISSING_M1, 0, 0);
      return false;
   }

   double high = m1[0].high;
   double low = m1[0].low;
   bool timestampsKnown = m1[0].time > 0;
   for(int k = 1; k < count; k++)
   {
      if(timestampsKnown && (m1[k].time <= m1[k - 1].time ||
         m1[k].time - m1[k - 1].time != 60))
      {
         TurtleExecutionEvidenceSet(evidence, UNAVAILABLE, M1_OHLC,
                                    M1_DISCONTINUITY,
                                    m1[0].time, m1[count - 1].time);
         return false;
      }
      high = MathMax(high, m1[k].high);
      low = MathMin(low, m1[k].low);
   }

   if(MathAbs(high - primaryHigh) > 1e-8 ||
      MathAbs(low - primaryLow) > 1e-8)
   {
      TurtleExecutionEvidenceSet(evidence, UNAVAILABLE, M1_OHLC,
                                 M1_PRIMARY_MISMATCH,
                                 m1[0].time, m1[count - 1].time);
      return false;
   }

   TurtleExecutionEvidenceSet(evidence, VERIFIED, M1_OHLC,
                              EXECUTION_REASON_NONE,
                              m1[0].time, m1[count - 1].time);
   return true;
}

bool TurtleResolveM1(State &state,
                     const TurtleParams &params,
                     int i,
                     double n,
                     const double &h[],
                     const double &l[],
                     const MqlRates &m1[],
                     ENUM_EXECUTION_POLICY policy,
                     ExecutionResult &result)
{
   ExecutionResultInitialize(result);
   result.policy = policy;

   int count = ArraySize(m1);
   double entryHigh = HH(h, i, TurtleEntryLen(params.system));
   double entryLow = LL(l, i, TurtleEntryLen(params.system));
   double exitHigh = HH(h, i, TurtleExitLen(params.system));
   double exitLow = LL(l, i, TurtleExitLen(params.system));

   if(!TurtleM1EvidenceValid(m1, count, h[i], l[i], result.evidence))
   {
      if(result.evidence.unavailableReason == MISSING_M1)
         result.trace = "M1 history has no bars for the primary bar";
      else if(result.evidence.unavailableReason == M1_DISCONTINUITY)
      {
         result.trace = "M1 timestamps are not continuous at 60-second intervals";
         if(m1[0].time > 0)
         {
            for(int k = 1; k < count; k++)
            {
               if(m1[k].time <= m1[k - 1].time ||
                  m1[k].time - m1[k - 1].time != 60)
               {
                  long delta = (long)m1[k].time - (long)m1[k - 1].time;
                  result.trace =
                     "M1 gap: " +
                     TimeToString(m1[k - 1].time,
                                  TIME_DATE | TIME_MINUTES) +
                     " -> " +
                     TimeToString(m1[k].time,
                                  TIME_DATE | TIME_MINUTES) +
                     " (delta=" + IntegerToString(delta) + " seconds)";
                  break;
               }
            }
         }
      }
      else if(result.evidence.unavailableReason == M1_PRIMARY_MISMATCH)
         result.trace = "Aggregated M1 OHLC does not match the primary bar";
      else
         result.trace = "M1 evidence is unavailable";
      return false;
   }

   int addHitIndex = -1;
   int stopHitIndex = -1;
   int exitHitIndex = -1;
   int entryUpIndex = -1;
   int entryDownIndex = -1;
   bool dualEntryInOneM1 = false;

   for(int k = 0; k < count; k++)
   {
      bool up = m1[k].high > entryHigh;
      bool dn = m1[k].low < entryLow;
      if(up && dn)
      {
         dualEntryInOneM1 = true;
         result.evidence.status = AMBIGUOUS;
         result.evidence.possibleSequences = "ENTRY_LONG;ENTRY_SHORT";
      }
      else if(up && entryUpIndex < 0)
         entryUpIndex = k;
      else if(dn && entryDownIndex < 0)
         entryDownIndex = k;

      if(state.dir != 0 && state.units > 0)
      {
         double addLevel = state.lastFill +
                           state.dir * 0.5 * state.n;
         bool addHit = state.dir > 0
                       ? m1[k].high >= addLevel
                       : m1[k].low <= addLevel;
         if(addHit && addHitIndex < 0) addHitIndex = k;

         bool stopHit = state.dir > 0
                        ? m1[k].low <= state.stop[state.units - 1]
                        : m1[k].high >= state.stop[state.units - 1];
         if(stopHit && stopHitIndex < 0) stopHitIndex = k;

         double channel = state.dir > 0 ? exitLow : exitHigh;
         bool exitHit = state.dir > 0
                        ? m1[k].low < channel
                        : m1[k].high > channel;
         if(exitHit && exitHitIndex < 0) exitHitIndex = k;
      }
   }

   if(dualEntryInOneM1)
   {
      result.trace = "Entry long and short both touch in the same M1";
      return false;
   }

   if(state.dir != 0 && stopHitIndex >= 0)
   {
      if(addHitIndex == stopHitIndex)
      {
         result.evidence.status = AMBIGUOUS;
         result.evidence.possibleSequences = "ADD,STOP;STOP";
         result.trace = "Add and stop touch in the same M1";
         return false;
      }
      if(exitHitIndex == stopHitIndex)
      {
         result.evidence.status = AMBIGUOUS;
         result.evidence.possibleSequences = "STOP,EXIT;EXIT,STOP";
         result.trace = "Stop and exit touch in the same M1";
         return false;
      }
   }

   if(state.dir != 0 && exitHitIndex >= 0 &&
      (entryUpIndex >= 0 || entryDownIndex >= 0) &&
      exitHitIndex == (entryUpIndex >= 0 ? entryUpIndex : entryDownIndex))
   {
      result.evidence.status = AMBIGUOUS;
      result.evidence.possibleSequences = "EXIT,ENTRY;ENTRY,EXIT";
      result.trace = "Entry and exit touch in the same M1";
      return false;
   }

   if(entryUpIndex >= 0 || entryDownIndex >= 0)
   {
      if(entryUpIndex >= 0 && entryDownIndex >= 0 &&
         entryUpIndex == entryDownIndex)
      {
         result.evidence.status = AMBIGUOUS;
         result.evidence.possibleSequences = "ENTRY_LONG;ENTRY_SHORT";
         return false;
      }
   }

   if(policy == CONSERVATIVE_BACKTEST &&
      result.evidence.status == AMBIGUOUS)
      return false;

   result.trace = "M1 evidence resolved without an ambiguous event";
   return true;
}

#endif
