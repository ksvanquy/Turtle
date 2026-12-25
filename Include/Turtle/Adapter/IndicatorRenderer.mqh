#ifndef TURTLE_ADAPTER_INDICATOR_RENDERER_MQH
#define TURTLE_ADAPTER_INDICATOR_RENDERER_MQH

const string TURTLE_LABEL_PREFIX = "TRTL_LBL_";
const string TURTLE_FONT_NAME = "Segoe UI Semibold";

const color TURTLE_CLR_LONG = C'38,166,154';
const color TURTLE_CLR_SHORT = C'239,83,80';
const color TURTLE_CLR_ADD = C'0,188,212';
const color TURTLE_CLR_EXIT = C'255,152,0';
const color TURTLE_CLR_STOP = C'233,30,99';

struct TurtleIndicatorLabel
{
   datetime t;
   double price;
   bool below;
   string key;
   string text;
   color clr;
};

TurtleIndicatorLabel g_turtleIndicatorLabels[];
int g_turtleIndicatorLabelCount = 0;
int g_turtleIndicatorCreatedLabels = 0;

color TurtleIndicatorDirColor(int dir)
{
   return dir > 0 ? TURTLE_CLR_LONG : TURTLE_CLR_SHORT;
}

string TurtleIndicatorUnitCode(int units, bool isFailsafe)
{
   return (isFailsafe ? "FS55 " : "") + IntegerToString(units) + "U";
}

string TurtleIndicatorStopCode(int unitsLeft)
{
   return unitsLeft > 0
          ? "STOP 2N →" + IntegerToString(unitsLeft) + "U"
          : "STOP 2N";
}

void TurtleIndicatorAppendBarLabel(string &bucket, const string code)
{
   if(StringLen(bucket) == 0)
      bucket = code;
   else if(StringFind(bucket, code) < 0)
      bucket += "·" + code;
}

void TurtleIndicatorPutText(string key, datetime t, double price,
                            string text, color clr, int anchor,
                            bool showLabels, int fontSize)
{
   if(!showLabels) return;
   string name = TURTLE_LABEL_PREFIX + key;
   int size = MathMax(7, MathMin(12, fontSize));

   if(ObjectFind(0, name) < 0)
   {
      if(!ObjectCreate(0, name, OBJ_TEXT, 0, t, price)) return;
      g_turtleIndicatorCreatedLabels++;
      ObjectSetString(0, name, OBJPROP_FONT, TURTLE_FONT_NAME);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_BACK, false);
   }
   else
   {
      datetime currentTime =
         (datetime)ObjectGetInteger(0, name, OBJPROP_TIME, 0);
      double currentPrice =
         ObjectGetDouble(0, name, OBJPROP_PRICE, 0);
      if(currentTime != t || MathAbs(currentPrice - price) > _Point * 0.5)
         ObjectMove(0, name, 0, t, price);
   }

   if(ObjectGetString(0, name, OBJPROP_TEXT) != text)
      ObjectSetString(0, name, OBJPROP_TEXT, text);
   if((int)ObjectGetInteger(0, name, OBJPROP_FONTSIZE) != size)
      ObjectSetInteger(0, name, OBJPROP_FONTSIZE, size);
   if((color)ObjectGetInteger(0, name, OBJPROP_COLOR) != clr)
      ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   if((int)ObjectGetInteger(0, name, OBJPROP_ANCHOR) != anchor)
      ObjectSetInteger(0, name, OBJPROP_ANCHOR, anchor);
}

void TurtleIndicatorAddLabel(string key, datetime t, double price,
                             bool below, string text, color clr)
{
   ArrayResize(g_turtleIndicatorLabels,
               g_turtleIndicatorLabelCount + 1, 256);
   g_turtleIndicatorLabels[g_turtleIndicatorLabelCount].t = t;
   g_turtleIndicatorLabels[g_turtleIndicatorLabelCount].price = price;
   g_turtleIndicatorLabels[g_turtleIndicatorLabelCount].below = below;
   g_turtleIndicatorLabels[g_turtleIndicatorLabelCount].key = key;
   g_turtleIndicatorLabels[g_turtleIndicatorLabelCount].text = text;
   g_turtleIndicatorLabels[g_turtleIndicatorLabelCount].clr = clr;
   g_turtleIndicatorLabelCount++;
}

void TurtleIndicatorLayoutLabels(bool showLabels, int fontSize, int labelGapPx)
{
   if(!showLabels || g_turtleIndicatorLabelCount == 0) return;

   int pixelsPerBar =
      1 << (int)ChartGetInteger(0, CHART_SCALE);
   int chartHeight =
      (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   double range =
      ChartGetDouble(0, CHART_PRICE_MAX, 0) -
      ChartGetDouble(0, CHART_PRICE_MIN, 0);
   if(chartHeight <= 0 || range <= 0) return;

   double pricePerPixel = range / chartHeight;
   TextSetFont(TURTLE_FONT_NAME,
               -10 * MathMax(7, MathMin(12, fontSize)));

   double boxLeft[], boxRight[], boxTop[], boxBottom[];
   ArrayResize(boxLeft, g_turtleIndicatorLabelCount);
   ArrayResize(boxRight, g_turtleIndicatorLabelCount);
   ArrayResize(boxTop, g_turtleIndicatorLabelCount);
   ArrayResize(boxBottom, g_turtleIndicatorLabelCount);
   int placed = 0;
   int gap = MathMax(3, labelGapPx);

   for(int k = 0; k < g_turtleIndicatorLabelCount; k++)
   {
      int shift = iBarShift(_Symbol, _Period,
                            g_turtleIndicatorLabels[k].t);
      if(shift < 0) continue;

      uint width = 0, height = 0;
      TextGetSize(g_turtleIndicatorLabels[k].text, width, height);
      double left =
         MathFloor((-(double)shift * pixelsPerBar - gap -
                    (double)width) / pixelsPerBar) * pixelsPerBar;
      double right = left + (double)width;
      double top =
         g_turtleIndicatorLabels[k].price -
         (height * 0.5) * pricePerPixel;
      double bottom =
         g_turtleIndicatorLabels[k].price +
         (height * 0.5) * pricePerPixel;

      bool moved = true;
      while(moved)
      {
         moved = false;
         for(int j = 0; j < placed; j++)
         {
            if(left < boxRight[j] + 3 &&
               right + 3 > boxLeft[j] &&
               top < boxBottom[j] + 2 * pricePerPixel &&
               bottom + 2 * pricePerPixel > boxTop[j])
            {
               left = MathFloor((boxLeft[j] - gap -
                                  (double)width) / pixelsPerBar) *
                      pixelsPerBar;
               right = left + (double)width;
               moved = true;
               break;
            }
         }
      }

      boxLeft[placed] = left;
      boxRight[placed] = right;
      boxTop[placed] = top;
      boxBottom[placed] = bottom;
      placed++;

      int index =
         (int)MathRound(-left / pixelsPerBar);
      datetime timeLeft =
         iTime(_Symbol, _Period,
               MathMin(iBars(_Symbol, _Period) - 1, index));
      if(timeLeft == 0)
         timeLeft = g_turtleIndicatorLabels[k].t;

      TurtleIndicatorPutText(
         g_turtleIndicatorLabels[k].key,
         timeLeft,
         g_turtleIndicatorLabels[k].price,
         g_turtleIndicatorLabels[k].text,
         g_turtleIndicatorLabels[k].clr,
         ANCHOR_LEFT,
         showLabels,
         fontSize);
   }
}

void TurtleIndicatorLayoutLiveLabels(bool showLabels, int fontSize,
                                     int labelGapPx)
{
   if(!showLabels) return;
   string channelName =
      TURTLE_LABEL_PREFIX + "LIVE_CH";
   string stopName =
      TURTLE_LABEL_PREFIX + "LIVE_SL";
   if(ObjectFind(0, channelName) < 0 ||
      ObjectFind(0, stopName) < 0)
      return;

   datetime channelTime =
      (datetime)ObjectGetInteger(0, channelName, OBJPROP_TIME, 0);
   double channelPrice =
      ObjectGetDouble(0, channelName, OBJPROP_PRICE, 0);
   double stopPrice =
      ObjectGetDouble(0, stopName, OBJPROP_PRICE, 0);
   string channelText =
      ObjectGetString(0, channelName, OBJPROP_TEXT);
   string stopText =
      ObjectGetString(0, stopName, OBJPROP_TEXT);

   TextSetFont(TURTLE_FONT_NAME,
               -10 * MathMax(7, MathMin(12, fontSize)));
   uint channelWidth = 0, channelHeight = 0;
   uint stopWidth = 0, stopHeight = 0;
   TextGetSize(channelText, channelWidth, channelHeight);
   TextGetSize(stopText, stopWidth, stopHeight);

   int chartHeight =
      (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   double range =
      ChartGetDouble(0, CHART_PRICE_MAX, 0) -
      ChartGetDouble(0, CHART_PRICE_MIN, 0);
   if(chartHeight <= 0 || range <= 0) return;

   double minimumGap =
      ((channelHeight + stopHeight) * 0.5 +
       MathMax(3, labelGapPx)) * range / chartHeight;
   if(MathAbs(channelPrice - stopPrice) >= minimumGap)
   {
      ObjectMove(0, stopName, 0, channelTime, stopPrice);
      return;
   }

   int bars = iBars(_Symbol, _Period);
   int shift = iBarShift(_Symbol, _Period, channelTime);
   if(bars <= 0 || shift < 0) return;

   int pixelsPerBar =
      1 << (int)ChartGetInteger(0, CHART_SCALE);
   int gap = MathMax(3, labelGapPx);
   int labelWidth = (int)MathMax(channelWidth, stopWidth);
   int barsLeft =
      (int)MathCeil((labelWidth + gap) / (double)pixelsPerBar);
   int stopShift = MathMin(bars - 1, shift + barsLeft);
   datetime stopTime = iTime(_Symbol, _Period, stopShift);
   if(stopTime != 0)
      ObjectMove(0, stopName, 0, stopTime, stopPrice);
}

void TurtleIndicatorClearLabels()
{
   g_turtleIndicatorLabelCount = 0;
   ObjectsDeleteAll(0, TURTLE_LABEL_PREFIX);
   g_turtleIndicatorCreatedLabels = 0;
}

void TurtleIndicatorClearBuffersFrom(double &enHi[], double &enLo[],
                                     double &exHi[], double &exLo[],
                                     double &stopLine[], double &buy[],
                                     double &sell[], double &addBuy[],
                                     double &addSell[], double &exit[],
                                     double &exit2[], double &n[],
                                     double &entryMid[],
                                     int start, int total)
{
   for(int i = start; i < total; i++)
   {
      enHi[i] = enLo[i] = exHi[i] = exLo[i] =
         stopLine[i] = EMPTY_VALUE;
      buy[i] = sell[i] = addBuy[i] = addSell[i] =
         EMPTY_VALUE;
      exit[i] = exit2[i] = n[i] = EMPTY_VALUE;
      entryMid[i] = EMPTY_VALUE;
   }
}

void TurtleIndicatorConfigurePlots()
{
   for(int p = 0; p < 13; p++)
      PlotIndexSetDouble(p, PLOT_EMPTY_VALUE, EMPTY_VALUE);

   PlotIndexSetInteger(5, PLOT_ARROW, 233);
   PlotIndexSetInteger(5, PLOT_ARROW_SHIFT, 10);
   PlotIndexSetInteger(6, PLOT_ARROW, 234);
   PlotIndexSetInteger(6, PLOT_ARROW_SHIFT, -10);
   PlotIndexSetInteger(7, PLOT_ARROW, 159);
   PlotIndexSetInteger(7, PLOT_ARROW_SHIFT, 0);
   PlotIndexSetInteger(8, PLOT_ARROW, 159);
   PlotIndexSetInteger(8, PLOT_ARROW_SHIFT, 0);
   PlotIndexSetInteger(9, PLOT_ARROW, 251);
   PlotIndexSetInteger(9, PLOT_ARROW_SHIFT, 0);
   PlotIndexSetInteger(11, PLOT_ARROW, 251);
   PlotIndexSetInteger(11, PLOT_ARROW_SHIFT, 0);
}

#endif
