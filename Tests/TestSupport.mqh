#ifndef TURTLE_TEST_SUPPORT_MQH
#define TURTLE_TEST_SUPPORT_MQH

#include <Turtle\Domain\ExecutionTypes.mqh>
#include <Turtle\Broker\TurtleBrokerReconcile.mqh>
#include <Turtle\Broker\TurtleBrokerTrade.mqh>
#include <Turtle\Engine\TurtleEngine.mqh>
#include <Turtle\Engine\ExecutionEventBuilder.mqh>
#include <Turtle\Engine\TurtleM1ReplayCompatibility.mqh>
#include <Turtle\Indicators\Donchian.mqh>
#include <Turtle\Indicators\TurtleN.mqh>
#include <Turtle\Risk\UnitSizing.mqh>

int g_passed = 0;
int g_failed = 0;

void Check(const string id, bool passed)
{
   if(passed)
      g_passed++;
   else
      g_failed++;
   PrintFormat("%s %s", passed ? "PASS" : "FAIL", id);
}

void CheckNear(const string id, double actual, double expected, double tolerance = 1e-8)
{
   Check(id, MathAbs(actual - expected) <= tolerance);
   if(MathAbs(actual - expected) > tolerance)
      PrintFormat("  expected=%.8f actual=%.8f", expected, actual);
}

void InitParams(TurtleParams &p, ENUM_TURTLE system, bool strict = true)
{
   p.system = system;
   p.allowSameBarReversal = false;
   p.strictEntryBar = strict;
   p.tick = 0.01;
   p.executionPolicy = CONSERVATIVE_BACKTEST;
   p.executionMode = EXECUTION_MODE_PRESENT;
}

void InitPrimary(double &h[], double &l[], double &c[])
{
   ArrayResize(h, 56);
   ArrayResize(l, 56);
   ArrayResize(c, 56);
   for(int i = 0; i < 56; i++)
   {
      h[i] = 100.0;
      l[i] = 90.0;
      c[i] = 95.0;
   }
}

void SetRate(MqlRates &r, double open, double high, double low, double close)
{
   ZeroMemory(r);
   r.open = open;
   r.high = high;
   r.low = low;
   r.close = close;
}

void SetOneRate(MqlRates &m1[], double open, double high, double low, double close)
{
   ArrayResize(m1, 1);
   SetRate(m1[0], open, high, low, close);
}

#endif
