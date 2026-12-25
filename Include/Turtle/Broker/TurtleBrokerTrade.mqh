#ifndef TURTLE_BROKER_TRADE_MQH
#define TURTLE_BROKER_TRADE_MQH

#include <Trade\Trade.mqh>

struct TurtleBrokerTradeResult
{
   bool succeeded;
   bool fillConfirmed;
   double fillPrice;
   uint retcode;
   ulong dealTicket;
   ulong orderTicket;
   string retcodeDescription;
};

void TurtleBrokerTradeResultInitialize(
   TurtleBrokerTradeResult &result)
{
   result.succeeded = false;
   result.fillConfirmed = false;
   result.fillPrice = 0.0;
   result.retcode = 0;
   result.dealTicket = 0;
   result.orderTicket = 0;
   result.retcodeDescription = "";
}

void TurtleBrokerTradeResultRead(
   CTrade &trade,
   TurtleBrokerTradeResult &result)
{
   result.retcode = trade.ResultRetcode();
   result.retcodeDescription =
      trade.ResultRetcodeDescription();
   result.dealTicket = trade.ResultDeal();
   result.orderTicket = trade.ResultOrder();
   result.fillPrice = trade.ResultPrice();
   result.succeeded =
      result.retcode == TRADE_RETCODE_DONE ||
      result.retcode == TRADE_RETCODE_NO_CHANGES;
   result.fillConfirmed =
      result.succeeded && result.fillPrice > 0.0;
}

bool TurtleBrokerTradeSucceeded(
   CTrade &trade,
   const string action,
   bool requestSucceeded)
{
   TurtleBrokerTradeResult result;
   TurtleBrokerTradeResultInitialize(result);
   TurtleBrokerTradeResultRead(trade, result);
   if(requestSucceeded && result.succeeded)
      return true;

   PrintFormat("TurtleEA: %s failed: %u %s",
               action, result.retcode,
               result.retcodeDescription);
   if(result.retcode == TRADE_RETCODE_DONE_PARTIAL ||
      result.retcode == TRADE_RETCODE_PLACED)
      return false;
   return false;
}

bool TurtleBrokerFillConfirmed(
   CTrade &trade,
   double fillPrice,
   const string action)
{
   TurtleBrokerTradeResult result;
   TurtleBrokerTradeResultInitialize(result);
   TurtleBrokerTradeResultRead(trade, result);
   if(fillPrice <= 0.0)
   {
      PrintFormat("TurtleEA: %s accepted without a confirmed fill price",
                  action);
      return false;
   }
   if(!result.succeeded)
   {
      PrintFormat("TurtleEA: %s fill not confirmed: %u %s",
                  action, result.retcode,
                  result.retcodeDescription);
      return false;
   }
   return true;
}

bool TurtleBrokerModifyNettingStop(
   CTrade &trade,
   ulong magicNumber,
   const string symbol,
   double stopPrice)
{
   trade.SetExpertMagicNumber(magicNumber);
   return trade.PositionModify(symbol, stopPrice, 0.0);
}

bool TurtleBrokerModifyHedgingStop(
   CTrade &trade,
   ulong magicNumber,
   ulong ticket,
   double stopPrice)
{
   trade.SetExpertMagicNumber(magicNumber);
   return trade.PositionModify(ticket, stopPrice, 0.0);
}

bool TurtleBrokerCloseHedgingTicket(
   CTrade &trade,
   ulong magicNumber,
   ulong ticket)
{
   trade.SetExpertMagicNumber(magicNumber);
   return ticket != 0 && trade.PositionClose(ticket);
}

bool TurtleBrokerCloseNetting(
   CTrade &trade,
   ulong magicNumber,
   const string symbol)
{
   trade.SetExpertMagicNumber(magicNumber);
   return trade.PositionClose(symbol);
}

bool TurtleBrokerSendEntry(
   CTrade &trade,
   int direction,
   double lots,
   const string symbol,
   double stopPrice,
   const string comment)
{
   return direction > 0
          ? trade.Buy(lots, symbol, 0.0, stopPrice, 0.0, comment)
          : trade.Sell(lots, symbol, 0.0, stopPrice, 0.0, comment);
}

bool TurtleBrokerTradeResultIsValid(
   const TurtleBrokerTradeResult &result)
{
   if(result.fillConfirmed && result.fillPrice <= 0.0)
      return false;
   if(result.succeeded &&
      result.retcode != TRADE_RETCODE_DONE &&
      result.retcode != TRADE_RETCODE_NO_CHANGES)
      return false;
   return true;
}

#endif
