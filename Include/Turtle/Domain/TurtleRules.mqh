#ifndef TURTLE_DOMAIN_RULES_MQH
#define TURTLE_DOMAIN_RULES_MQH

#include <Turtle\Domain\TurtleTypes.mqh>

const int N_PERIOD = 20, MAX_UNITS = 4, FAILSAFE = 55;

int    TurtleEntryLen(ENUM_TURTLE sys) { return sys == SYSTEM_1 ? 20 : 55; }

int    TurtleExitLen(ENUM_TURTLE sys)  { return sys == SYSTEM_1 ? 10 : 20; }

#endif
