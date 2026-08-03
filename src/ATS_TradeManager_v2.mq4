//+------------------------------------------------------------------+
//|                                                    ATS Trade Manager V2
//|                                        Copyright 2026, Hevit + OpenAI
//|                                            https://github.com/hevitq
//+------------------------------------------------------------------+
#property strict
#property version   "2.0.0"
#property description "ATS Trade Manager V2"
#property description "BreakEven / Partial Close / Trailing Stop"
#property description "Optimized for XAUUSD & XAUUSDc"

//==========================================================
// Version Information
//==========================================================

#define EA_NAME             "ATS Trade Manager V2"
#define EA_VERSION          "2.0.0-alpha"
#define EA_BUILD            "0001"

//==========================================================
// Input - General
//==========================================================

input bool      EnableEA               = true;
input bool      EnableLog              = true;
input bool      EnablePanel            = true;
input bool      EnableTimer            = true;

//==========================================================
// Input - Symbol
//==========================================================

input bool      TradeCurrentSymbolOnly = true;
input bool      EnableGoldOptimize     = true;

//==========================================================
// Input - Magic Number
//==========================================================

input bool      UseMagicNumber         = false;
input int       MagicNumber            = 0;

//==========================================================
// Input - Spread Filter
//==========================================================

input bool      EnableSpreadFilter     = false;
input double    MaxSpread              = 50;

//==========================================================
// Input - BreakEven
//==========================================================

input bool      EnableBreakEven        = true;
input double    BreakEvenTrigger       = 300;
input double    BreakEvenLock          = 20;

//==========================================================
// Input - Partial Close
//==========================================================

input bool      EnablePartialClose     = true;

input double    PartialTarget1         = 300;
input double    PartialPercent1        = 50;

input double    PartialTarget2         = 600;
input double    PartialPercent2        = 50;

//==========================================================
// Input - Trailing Stop
//==========================================================

enum ENUM_TRAILING_MODE
{
   TRAIL_INDIVIDUAL = 0,
   TRAIL_BASKET     = 1
};

input ENUM_TRAILING_MODE TrailingMode = TRAIL_INDIVIDUAL;

input bool      EnableTrailing         = true;
input double    TrailStart             = 400;
input double    TrailStep              = 100;

//==========================================================
// Input - Timer
//==========================================================

input int       TimerInterval          = 1;

//==========================================================
// Global Variables
//==========================================================

double gPip = Point;
double gSpread = 0;

bool   gIsGold = false;
bool   gIsFiveDigit = false;

datetime gLastLogTime = 0;

//==========================================================
// Trade State
//==========================================================

enum ENUM_TRADE_STATE
{
   STATE_NONE = 0,
   STATE_BREAK_EVEN,
   STATE_PARTIAL_1,
   STATE_PARTIAL_2,
   STATE_TRAILING,
   STATE_FINISHED
};

//==========================================================
// Trade Snapshot
//==========================================================

struct TradeSnapshot
{
   int       ticket;
   int       magic;
   int       type;

   string    symbol;
   string    comment;

   double    lots;

   double    openPrice;
   double    stopLoss;
   double    takeProfit;

   double    profit;
   double    swap;
   double    commission;

   datetime  openTime;

   bool      selected;
};

//==========================================================
// Basket Information
//==========================================================

struct BasketInfo
{
   int      totalOrders;

   double   totalLots;

   double   totalProfit;

   double   averagePrice;

   double   floatingProfit;
};

//==========================================================
// Runtime Statistics
//==========================================================

struct RuntimeStatistics
{
   int      scannedOrders;

   int      managedOrders;

   int      modifiedOrders;

   int      closedOrders;

   int      failedOrders;

   datetime lastUpdate;
};

//==========================================================
// Global Runtime Objects
//==========================================================

TradeSnapshot      gOrders[500];

BasketInfo         gBuyBasket;
BasketInfo         gSellBasket;

RuntimeStatistics  gStats;

//==========================================================
// Utility
//==========================================================

/*
------------------------------------------------------------

Function:
GetPipValue

Description:
Return pip size according to symbol digits.

Parameters:
None

Returns:
double

------------------------------------------------------------
*/
double GetPipValue()
{
   if(Digits == 3 || Digits == 5)
      return(Point * 10.0);

   return(Point);
}

/*
------------------------------------------------------------

Function:
IsGoldSymbol

Description:
Check whether current symbol is Gold.

Parameters:
symbol

Returns:
bool

------------------------------------------------------------
*/
bool IsGoldSymbol(string symbol)
{
   symbol = StringUpper(symbol);

   if(StringFind(symbol,"XAU") >= 0)
      return(true);

   return(false);
}

/*
------------------------------------------------------------

Function:
RefreshEnvironment

Description:
Refresh broker environment information.

Parameters:
None

Returns:
None

------------------------------------------------------------
*/
void RefreshEnvironment()
{
   gPip = GetPipValue();

   gSpread = MarketInfo(Symbol(),MODE_SPREAD);

   if(Digits == 3 || Digits == 5)
      gSpread /= 10.0;

   gIsFiveDigit = (Digits == 3 || Digits == 5);

   gIsGold = IsGoldSymbol(Symbol());
}

//==========================================================
// Logger
//==========================================================

enum ENUM_LOG_LEVEL
{
   LOG_INFO = 0,
   LOG_WARNING,
   LOG_ERROR,
   LOG_DEBUG
};

/*
------------------------------------------------------------

Function:
Log

Description:
Print formatted log message.

Parameters:
level   : Log level.
module  : Module name.
message : Log message.

Returns:
None.

------------------------------------------------------------
*/
void Log(ENUM_LOG_LEVEL level,string module,string message)
{
   if(!EnableLog)
      return;

   string prefix="INFO";

   switch(level)
   {
      case LOG_WARNING:
         prefix="WARN";
         break;

      case LOG_ERROR:
         prefix="ERROR";
         break;

      case LOG_DEBUG:
         prefix="DEBUG";
         break;
   }

   Print(
      "[",
      EA_NAME,
      "][",
      EA_BUILD,
      "][",
      prefix,
      "][",
      module,
      "] ",
      message
   );
}

/*
------------------------------------------------------------

Function:
LogTrade

Description:
Print trade information.

Parameters:
module
ticket
message

Returns:
None.

------------------------------------------------------------
*/
void LogTrade(string module,int ticket,string message)
{
   if(!EnableLog)
      return;

   Print(
      "[",
      EA_NAME,
      "][",
      module,
      "][Ticket:",
      ticket,
      "] ",
      message
   );
}

/*
------------------------------------------------------------

Function:
LogError

Description:
Print MT4 error.

Parameters:
module

Returns:
None.

------------------------------------------------------------
*/
void LogError(string module)
{
   int error=GetLastError();

   Print(
      "[",
      EA_NAME,
      "][ERROR][",
      module,
      "] Code=",
      error
   );

   ResetLastError();
}

//==========================================================
// Format Helper
//==========================================================

/*
------------------------------------------------------------

Function:
PriceToString

Description:
Convert price to string.

Parameters:
price

Returns:
string

------------------------------------------------------------
*/
string PriceToString(double price)
{
   return(DoubleToString(price,Digits));
}

/*
------------------------------------------------------------

Function:
LotToString

Description:
Convert lot to string.

Parameters:
lot

Returns:
string

------------------------------------------------------------
*/
string LotToString(double lot)
{
   return(DoubleToString(lot,2));
}

/*
------------------------------------------------------------

Function:
ProfitToString

Description:
Convert profit to string.

Parameters:
profit

Returns:
string

------------------------------------------------------------
*/
string ProfitToString(double profit)
{
   return(DoubleToString(profit,2));
}

/*
------------------------------------------------------------

Function:
PipsToPrice

Description:
Convert pips into broker price.

Parameters:
pips

Returns:
double

------------------------------------------------------------
*/
double PipsToPrice(double pips)
{
   return(pips*gPip);
}

/*
------------------------------------------------------------

Function:
PriceToPips

Description:
Convert price difference into pips.

Parameters:
price

Returns:
double

------------------------------------------------------------
*/
double PriceToPips(double price)
{
   if(gPip<=0)
      return(0);

   return(price/gPip);
}

//==========================================================
// Validation
//==========================================================

/*
------------------------------------------------------------

Function:
IsTradeAllowedNow

Description:
Validate trading environment.

Parameters:
None

Returns:
bool

------------------------------------------------------------
*/
bool IsTradeAllowedNow()
{
   if(!EnableEA)
      return(false);

   if(!IsTradeAllowed())
      return(false);

   if(IsStopped())
      return(false);

   if(EnableSpreadFilter && gSpread>MaxSpread)
      return(false);

   return(true);
}

//==========================================================
// Panel
//==========================================================

string PANEL_NAME = "ATS_TM_PANEL";

/*
------------------------------------------------------------

Function:
CreatePanel

Description:
Create EA information panel.

Parameters:
None

Returns:
None

------------------------------------------------------------
*/
void CreatePanel()
{
   if(!EnablePanel)
      return;

   ObjectDelete(0,PANEL_NAME);

   ObjectCreate(0,PANEL_NAME,OBJ_LABEL,0,0,0);

   ObjectSetInteger(0,PANEL_NAME,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,PANEL_NAME,OBJPROP_XDISTANCE,10);
   ObjectSetInteger(0,PANEL_NAME,OBJPROP_YDISTANCE,20);

   ObjectSetString(
      0,
      PANEL_NAME,
      OBJPROP_TEXT,
      EA_NAME+" "+EA_VERSION
   );

   ObjectSetInteger(
      0,
      PANEL_NAME,
      OBJPROP_COLOR,
      clrLime
   );

   ObjectSetInteger(
      0,
      PANEL_NAME,
      OBJPROP_FONTSIZE,
      10
   );
}

/*
------------------------------------------------------------

Function:
UpdatePanel

Description:
Refresh panel information.

Parameters:
None

Returns:
None

------------------------------------------------------------
*/
void UpdatePanel()
{
   if(!EnablePanel)
      return;

   string text="";

   text+=EA_NAME+"\n";

   text+="Version : "+EA_VERSION+"\n";

   text+="Build : "+EA_BUILD+"\n";

   text+="\n";

   text+="Symbol : "+Symbol()+"\n";

   text+="Spread : "+DoubleToString(gSpread,1)+"\n";

   text+="Orders : "+IntegerToString(gStats.managedOrders)+"\n";

   text+="Modified : "+IntegerToString(gStats.modifiedOrders)+"\n";

   text+="Closed : "+IntegerToString(gStats.closedOrders)+"\n";

   ObjectSetString(
      0,
      PANEL_NAME,
      OBJPROP_TEXT,
      text
   );
}

/*
------------------------------------------------------------

Function:
DestroyPanel

Description:
Remove panel.

Parameters:
None

Returns:
None

------------------------------------------------------------
*/
void DestroyPanel()
{
   ObjectDelete(0,PANEL_NAME);
}

//==========================================================
// Expert Events
//==========================================================

int OnInit()
{
   RefreshEnvironment();

   CreatePanel();

   if(EnableTimer)
      EventSetTimer(TimerInterval);

   Log(LOG_INFO,"SYSTEM","Initialization completed.");

   return(INIT_SUCCEEDED);
}

void OnDeinit(const int reason)
{
   if(EnableTimer)
      EventKillTimer();

   DestroyPanel();

   Log(LOG_INFO,"SYSTEM","EA removed.");
}

void OnTimer()
{
   RefreshEnvironment();

   UpdatePanel();
}

void OnTick()
{
   RefreshEnvironment();

   UpdatePanel();
}