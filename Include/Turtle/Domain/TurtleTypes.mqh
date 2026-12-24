#ifndef TURTLE_DOMAIN_TYPES_MQH
#define TURTLE_DOMAIN_TYPES_MQH

enum ENUM_TURTLE { SYSTEM_1 = 1, SYSTEM_2 = 2 };

struct TurtleParams
{
   ENUM_TURTLE system;
   bool        allowSameBarReversal;
   bool        strictEntryBar;
   double      tick;                 // SYMBOL_TRADE_TICK_SIZE
};

#endif
