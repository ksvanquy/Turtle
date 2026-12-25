#property script_show_inputs

#include "..\TestSupport.mqh"

void OnStart()
{
   CheckNear("TC005_unit_lots_uses_initial_2N_stop", TurtleUnitLotsFromSpec(2.0, 10000.0, 1.0,
             1.0, 0.01, 0.1, 0.01, 100.0), 0.25);
   CheckNear("TC006_tick_value_loss_used", TurtleUnitLotsFromSpec(2.0, 10000.0, 1.0,
             2.0, 0.01, 0.1, 0.01, 100.0), 0.1);
   CheckNear("TC006_tick_size_used", TurtleUnitLotsFromSpec(2.0, 10000.0, 1.0,
             1.0, 0.02, 0.1, 0.01, 100.0), 0.5);
   CheckNear("TC006_2N_lots_are_half_of_1N_lots",
             TurtleUnitLotsFromSpec(2.0, 10000.0, 1.0,
             1.0, 0.01, 0.1, 0.01, 100.0),
             0.5 / 2.0);
   CheckNear("TC007_below_minimum", TurtleUnitLotsFromSpec(2.0, 10000.0, 1.0,
             1.0, 0.01, 0.1, 0.6, 100.0), 0.0);
   CheckNear("TC007_maximum_cap", TurtleUnitLotsFromSpec(0.1, 10000.0, 1.0,
             1.0, 0.01, 0.1, 0.01, 0.4), 0.4);

   double tv = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE_LOSS);
   double ts = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   double step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   double minLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double maxLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   double expected = TurtleUnitLotsFromSpec(2.0, 10000.0, 1.0,
                                             tv, ts, step, minLot, maxLot);
   CheckNear("TC008_symbol_tick_specs", TurtleUnitLots(_Symbol, 2.0, 10000.0, 1.0),
             expected);

   PrintFormat("TestUnitSizing: %d passed, %d failed", g_passed, g_failed);
}
