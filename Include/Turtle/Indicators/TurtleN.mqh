#ifndef TURTLE_INDICATORS_TURTLE_N_MQH
#define TURTLE_INDICATORS_TURTLE_N_MQH

#include <Turtle\Domain\TurtleRules.mqh>

double TurtleN(int i, double prevN, const double &h[], const double &l[], const double &c[])
{
   if(i < N_PERIOD) return EMPTY_VALUE;
   if(i == N_PERIOD)
   {
      double sum = 0;
      for(int k = 1; k <= N_PERIOD; k++)
         sum += MathMax(h[k], c[k - 1]) - MathMin(l[k], c[k - 1]);
      return sum / N_PERIOD;
   }
   double tr = MathMax(h[i], c[i - 1]) - MathMin(l[i], c[i - 1]);
   return ((N_PERIOD - 1) * prevN + tr) / N_PERIOD;
}

#endif
