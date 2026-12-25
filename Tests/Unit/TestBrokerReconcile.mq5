#property script_show_inputs

#include "..\TestSupport.mqh"

void OnStart()
{
   Check("TC050_flat_conflict_detected",
         TurtleReconcileFlatConflict(true));
   Check("TC051_flat_no_conflict",
         !TurtleReconcileFlatConflict(false));

   MqlTick tick;
   tick.bid = 99.0;
   tick.ask = 99.1;
   Check("TC052_long_missing_unit_stop_reached",
         TurtleReconcileUnitMissingStopReached(1, 99.0, tick));
   Check("TC053_short_missing_unit_stop_reached",
         TurtleReconcileUnitMissingStopReached(-1, 99.1, tick));
   Check("TC054_missing_unit_stop_not_reached",
         !TurtleReconcileUnitMissingStopReached(1, 98.0, tick));

   TurtleBrokerTradeResult tradeResult;
   TurtleBrokerTradeResultInitialize(tradeResult);
   tradeResult.succeeded = true;
   tradeResult.retcode = TRADE_RETCODE_DONE;
   tradeResult.fillConfirmed = true;
   tradeResult.fillPrice = 100.0;
   Check("TC055_broker_trade_result_valid",
         TurtleBrokerTradeResultIsValid(tradeResult));

   TurtleBrokerTradeResult invalidTrade = tradeResult;
   invalidTrade.fillConfirmed = true;
   invalidTrade.fillPrice = 0.0;
   Check("TC056_broker_fill_requires_price",
         !TurtleBrokerTradeResultIsValid(invalidTrade));

   PrintFormat("TestBrokerReconcile: %d passed, %d failed",
               g_passed, g_failed);
}
