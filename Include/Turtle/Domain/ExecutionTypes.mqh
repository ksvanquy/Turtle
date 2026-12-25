#ifndef TURTLE_DOMAIN_EXECUTION_TYPES_MQH
#define TURTLE_DOMAIN_EXECUTION_TYPES_MQH

#define MAX_EXECUTION_EVENTS 64

enum ENUM_EXECUTION_EVIDENCE_STATUS
{
   VERIFIED,
   AMBIGUOUS,
   UNAVAILABLE
};

enum ENUM_EXECUTION_EVIDENCE_SOURCE
{
   PRIMARY_OHLC,
   M1_OHLC,
   TICK_HISTORY,
   LIVE_QUOTE,
   BROKER_FILL,
   BROKER_STATE
};

enum ENUM_EXECUTION_POLICY
{
   VERIFIED_ONLY,
   CONSERVATIVE_BACKTEST,
   BROKER_CONFIRMED
};

enum ENUM_TURTLE_EXECUTION_MODE
{
   EXECUTION_MODE_PRESENT,
   EXECUTION_MODE_HISTORICAL
};

enum ENUM_EXECUTION_EVENT_TYPE
{
   EXECUTION_ENTRY,
   EXECUTION_ADD,
   EXECUTION_STOP,
   EXECUTION_EXIT
};

enum ENUM_EXECUTION_UNAVAILABLE_REASON
{
   EXECUTION_REASON_NONE,
   MISSING_M1,
   M1_DISCONTINUITY,
   M1_PRIMARY_MISMATCH,
   MISSING_TICKS,
   BROKER_CONFIRMATION_PENDING,
   BROKER_FILL_UNKNOWN,
   INSUFFICIENT_EVIDENCE
};

struct ExecutionEvidence
{
   ENUM_EXECUTION_EVIDENCE_STATUS status;
   ENUM_EXECUTION_EVIDENCE_SOURCE source;
   ENUM_EXECUTION_UNAVAILABLE_REASON unavailableReason;
   datetime sourceFrom;
   datetime sourceTo;
   string verifiedSequence;
   string possibleSequences;
};

struct ExecutionStateSnapshot
{
   int    dir;
   int    units;
   bool   reduced;
   bool   isFailsafe;
   double n;
   double lastFill;
   double stop[4];
};

struct ExecutionEvent
{
   ENUM_EXECUTION_EVENT_TYPE type;
   int    direction;
   int    unitIndex;
   double level;
   double fillPrice;
   datetime timestamp;
   ExecutionEvidence evidence;
   ENUM_EXECUTION_POLICY policy;
   ExecutionStateSnapshot stateBefore;
   ExecutionStateSnapshot stateAfter;
};

struct ExecutionResult
{
   ExecutionEvidence evidence;
   ENUM_EXECUTION_POLICY policy;
   ExecutionEvent events[MAX_EXECUTION_EVENTS];
   int eventCount;
   bool stateChanged;
   string trace;
};

void ExecutionEvidenceInitialize(ExecutionEvidence &evidence)
{
   ZeroMemory(evidence);
   evidence.status = UNAVAILABLE;
   evidence.source = PRIMARY_OHLC;
   evidence.unavailableReason = EXECUTION_REASON_NONE;
   evidence.verifiedSequence = "";
   evidence.possibleSequences = "";
}

void ExecutionResultInitialize(ExecutionResult &result)
{
   ExecutionEvidenceInitialize(result.evidence);
   result.policy = VERIFIED_ONLY;
   for(int i = 0; i < MAX_EXECUTION_EVENTS; i++)
      ZeroMemory(result.events[i]);
   result.eventCount = 0;
   result.stateChanged = false;
   result.trace = "";
}

bool ExecutionEvidenceStatusIsValid(
   ENUM_EXECUTION_EVIDENCE_STATUS status)
{
   return status == VERIFIED ||
          status == AMBIGUOUS ||
          status == UNAVAILABLE;
}

bool ExecutionEvidenceSourceIsValid(
   ENUM_EXECUTION_EVIDENCE_SOURCE source)
{
   return source == PRIMARY_OHLC ||
          source == M1_OHLC ||
          source == TICK_HISTORY ||
          source == LIVE_QUOTE ||
          source == BROKER_FILL ||
          source == BROKER_STATE;
}

bool ExecutionPolicyIsValid(
   ENUM_EXECUTION_POLICY policy)
{
   return policy == VERIFIED_ONLY ||
          policy == CONSERVATIVE_BACKTEST ||
          policy == BROKER_CONFIRMED;
}

bool ExecutionEventTypeIsValid(
   ENUM_EXECUTION_EVENT_TYPE type)
{
   return type == EXECUTION_ENTRY ||
          type == EXECUTION_ADD ||
          type == EXECUTION_STOP ||
          type == EXECUTION_EXIT;
}

bool ExecutionUnavailableReasonIsValid(
   ENUM_EXECUTION_UNAVAILABLE_REASON reason)
{
   return reason == EXECUTION_REASON_NONE ||
          reason == MISSING_M1 ||
          reason == M1_DISCONTINUITY ||
          reason == M1_PRIMARY_MISMATCH ||
          reason == MISSING_TICKS ||
          reason == BROKER_CONFIRMATION_PENDING ||
          reason == BROKER_FILL_UNKNOWN ||
          reason == INSUFFICIENT_EVIDENCE;
}

bool ExecutionEvidenceIsValid(
   const ExecutionEvidence &evidence)
{
   if(!ExecutionEvidenceStatusIsValid(evidence.status))
      return false;
   if(!ExecutionEvidenceSourceIsValid(evidence.source))
      return false;
   if(!ExecutionUnavailableReasonIsValid(
         evidence.unavailableReason))
      return false;
   if(evidence.status == UNAVAILABLE &&
      evidence.unavailableReason == EXECUTION_REASON_NONE)
      return false;
   if(evidence.status == VERIFIED &&
      evidence.unavailableReason != EXECUTION_REASON_NONE)
      return false;
   return true;
}

bool ExecutionResultIsValid(
   const ExecutionResult &result)
{
   if(!ExecutionEvidenceIsValid(result.evidence))
      return false;
   if(!ExecutionPolicyIsValid(result.policy))
      return false;
   if(result.eventCount < 0 ||
      result.eventCount > MAX_EXECUTION_EVENTS)
      return false;
   if(result.stateChanged && result.eventCount == 0)
      return false;
   return true;
}

string ExecutionEvidenceStatusToString(ENUM_EXECUTION_EVIDENCE_STATUS status)
{
   if(status == VERIFIED) return "VERIFIED";
   if(status == AMBIGUOUS) return "AMBIGUOUS";
   return "UNAVAILABLE";
}

string ExecutionEvidenceSourceToString(ENUM_EXECUTION_EVIDENCE_SOURCE source)
{
   if(source == PRIMARY_OHLC) return "PRIMARY_OHLC";
   if(source == M1_OHLC) return "M1_OHLC";
   if(source == TICK_HISTORY) return "TICK_HISTORY";
   if(source == LIVE_QUOTE) return "LIVE_QUOTE";
   if(source == BROKER_FILL) return "BROKER_FILL";
   if(source == BROKER_STATE) return "BROKER_STATE";
   return "UNKNOWN";
}

string ExecutionPolicyToString(ENUM_EXECUTION_POLICY policy)
{
   if(policy == VERIFIED_ONLY) return "VERIFIED_ONLY";
   if(policy == CONSERVATIVE_BACKTEST) return "CONSERVATIVE_BACKTEST";
   if(policy == BROKER_CONFIRMED) return "BROKER_CONFIRMED";
   return "UNKNOWN";
}

string ExecutionUnavailableReasonToString(
   ENUM_EXECUTION_UNAVAILABLE_REASON reason)
{
   if(reason == EXECUTION_REASON_NONE) return "NONE";
   if(reason == MISSING_M1) return "MISSING_M1";
   if(reason == M1_DISCONTINUITY) return "M1_DISCONTINUITY";
   if(reason == M1_PRIMARY_MISMATCH) return "M1_PRIMARY_MISMATCH";
   if(reason == MISSING_TICKS) return "MISSING_TICKS";
   if(reason == BROKER_CONFIRMATION_PENDING) return "BROKER_CONFIRMATION_PENDING";
   if(reason == BROKER_FILL_UNKNOWN) return "BROKER_FILL_UNKNOWN";
   if(reason == INSUFFICIENT_EVIDENCE) return "INSUFFICIENT_EVIDENCE";
   return "UNKNOWN";
}

string ExecutionEventTypeToString(ENUM_EXECUTION_EVENT_TYPE type)
{
   if(type == EXECUTION_ENTRY) return "ENTRY";
   if(type == EXECUTION_ADD) return "ADD";
   if(type == EXECUTION_STOP) return "STOP";
   if(type == EXECUTION_EXIT) return "EXIT";
   return "UNKNOWN";
}

#endif
