#ifndef TURTLE_RISK_UNIT_SIZING_MQH
#define TURTLE_RISK_UNIT_SIZING_MQH

double TurtleUnitLotsFromSpec(double n, double capital, double riskPercent,
                              double tickValueLoss, double tickSize, double volumeStep,
                              double volumeMin, double volumeMax)
{
   if(n <= 0 || tickValueLoss <= 0 || tickSize <= 0 || volumeStep <= 0) return 0;
   const double stopDistanceN = 2.0 * n;
   double lots = capital * riskPercent / 100.0
                 / (stopDistanceN / tickSize * tickValueLoss);
   lots = MathFloor(lots / volumeStep + 1e-8) * volumeStep;
   if(lots < volumeMin) return 0;
   return MathMin(lots, volumeMax);
}

// Number of lots for one Unit; capital is the equity used for risk sizing.

double TurtleUnitLots(string symbol, double n, double capital, double riskPercent)
{
   double tv   = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_VALUE_LOSS);
   double ts   = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_SIZE);
   double step = SymbolInfoDouble(symbol, SYMBOL_VOLUME_STEP);
   double minLot = SymbolInfoDouble(symbol, SYMBOL_VOLUME_MIN);
   double maxLot = SymbolInfoDouble(symbol, SYMBOL_VOLUME_MAX);
   return TurtleUnitLotsFromSpec(n, capital, riskPercent, tv, ts, step, minLot, maxLot);
}

#endif
