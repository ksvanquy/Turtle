#ifndef TURTLE_INDICATORS_DONCHIAN_MQH
#define TURTLE_INDICATORS_DONCHIAN_MQH

double HH(const double &h[], int i, int len) { return h[ArrayMaximum(h, i - len, len)]; }

double LL(const double &l[], int i, int len) { return l[ArrayMinimum(l, i - len, len)]; }

double MID(const double &h[], const double &l[], int i, int len)
{
   return (HH(h, i, len) + LL(l, i, len)) * 0.5;
}

#endif
