#ifndef TURTLE_DOMAIN_STATE_MQH
#define TURTLE_DOMAIN_STATE_MQH

#include <Turtle\Domain\TurtleTypes.mqh>

struct VirtualState
{
   bool   active;
   int    dir;
   double entry;
   double stop;
   bool   lastWin;
   bool   hasHistory;
};

struct State
{
   int          dir;
   int          units;
   bool         reduced;
   bool         isFailsafe;
   double       n;
   double       lastFill;
   double       stop[4];
   VirtualState virt;
};

struct TurtleBar
{
   double enHi, enLo, exHi, exLo;

   int    entryDir;
   double entryPx;
   bool   entryFailsafe;

   int    addDir;        // chỉ giữ lần nhồi cuối trên nến
   double addPx;
   int    addUnits;      // tổng Unit sau lần nhồi

   int    exitDir;       // thoát của vị thế đang giữ
   double exitPx;
   bool   exitByStop;
   bool   exitByChannel;
   int    exitUnitsLeft;

   int    exit2Dir;      // lệnh vừa đảo chiều bị stop ngay
   double exit2Px;
   int    exit2UnitsLeft;
   bool   exit2ByChannel;
};

#endif
