//+------------------------------------------------------------------+
//|                                                ATS Trade Manager |
//|                               Copyright 2026 Hevit + OpenAI      |
//|                      https://github.com/hevitq/breakeven          |
//+------------------------------------------------------------------+

#property strict
#property version   "2.0.0"
#property copyright "Hevit"
#property link      "https://github.com/hevitq/breakeven"

#define EA_NAME        "ATS Trade Manager V2"
#define EA_VERSION     "2.0.0"
#define EA_BUILD       "0002"

#define MAX_ORDERS     500
#define INVALID_PRICE  (-1.0)

//======================================================
// General
//======================================================

input bool EnableEA = true;

input bool EnableLog = true;

input bool EnablePanel = true;

input bool EnableTimer = true;

input int TimerInterval = 1;


//======================================================
// Symbol Filter
//======================================================

enum ENUM_SYMBOL_FILTER
{
   SYMBOL_CURRENT = 0,
   SYMBOL_ALL,
   SYMBOL_GOLD_ONLY
};

input ENUM_SYMBOL_FILTER SymbolFilter = SYMBOL_GOLD_ONLY;


//======================================================
// Magic Filter
//======================================================

input bool UseMagicNumber = false;

input int MagicNumber = 0;


//======================================================
// Gold Optimize
//======================================================

input bool OptimizeGold = true;


//======================================================
// Retry
//======================================================

input int RetryCount = 5;

input int RetryDelay = 300;


//======================================================
// Logger
//======================================================

input bool LogInfo = true;

input bool LogDebug = false;

input bool LogError = true;


//======================================================
// Panel
//======================================================

input color PanelColor = clrLime;

input int PanelFontSize = 10;

//======================================================
// BreakEven
//======================================================

enum ENUM_BE_MODE
{
   BE_OFF = 0,
   BE_INDIVIDUAL,
   BE_BASKET
};

input ENUM_BE_MODE BreakEvenMode = BE_INDIVIDUAL;

input double BreakEvenStart = 300;

input double BreakEvenOffset = 20;

//======================================================
// Partial Close
//======================================================

input bool EnablePartial = true;

input double PartialTarget1 = 300;
input double PartialClose1 = 50;

input double PartialTarget2 = 600;
input double PartialClose2 = 30;

input double PartialTarget3 = 1000;
input double PartialClose3 = 20;

//======================================================
// Trailing Stop
//======================================================

enum ENUM_TRAILING_MODE
{
   TRAIL_ORDER = 0,
   TRAIL_BASKET
};

input ENUM_TRAILING_MODE TrailingMode = TRAIL_ORDER;

input bool EnableTrailing = true;

input bool OnlyProfitOrder = true;

input double TrailStart = 400;

input double TrailDistance = 150;

input double TrailStep = 20;

//======================================================
// Basket
//======================================================

input bool EnableBasket = true;

input double BasketProfitTarget = 50;

input bool CloseBuyBasket = true;

input bool CloseSellBasket = true;


//======================================================
// Runtime Structures
//======================================================

enum ENUM_ORDER_STAGE
{
   STAGE_NONE = 0,
   STAGE_BREAK_EVEN,
   STAGE_PARTIAL_1,
   STAGE_PARTIAL_2,
   STAGE_PARTIAL_3,
   STAGE_TRAILING
};

struct TradeInfo
{
   int ticket;

   int magic;

   int type;

   string symbol;

   string comment;

   double lots;

   double openPrice;

   double stopLoss;

   double takeProfit;

   double currentPrice;

   double profit;

   double swap;

   double commission;

   double netProfit;

   double pips;

   datetime openTime;

   bool isBuy;

   bool isSell;

   bool isProfit;

   ENUM_ORDER_STAGE stage;
};

struct BasketInfo
{
   int orders;

   double lots;

   double averagePrice;

   double floatingProfit;

   double totalProfit;
};

struct RuntimeInfo
{
   int totalOrders;

   int buyOrders;

   int sellOrders;

   int managedOrders;

   int modifiedOrders;

   int closedOrders;

   int failedOrders;

   datetime lastScan;
};

//======================================================
// Runtime
//======================================================

TradeInfo gTrades[MAX_ORDERS];

RuntimeInfo gRuntime;

BasketInfo gBuyBasket;

BasketInfo gSellBasket;

double gPip = 0.0;

double gSpread = 0.0;

double gBid = 0.0;

double gAsk = 0.0;

bool gIsGold = false;

bool gIsFiveDigit = false;

/*
------------------------------------------------------------

Function:
NormalizePrice

Description:
Normalize price according to current symbol digits.

Parameters:
price

Returns:
Normalized price.

------------------------------------------------------------
*/
double NormalizePrice(double price)
{
   return NormalizeDouble(price,Digits);
}

/*
------------------------------------------------------------

Function:
NormalizeLot

Description:
Normalize lot according to broker lot step.

Parameters:
lot

Returns:
Normalized lot.

------------------------------------------------------------
*/
double NormalizeLot(double lot)
{
   double step=MarketInfo(Symbol(),MODE_LOTSTEP);

   double minLot=MarketInfo(Symbol(),MODE_MINLOT);

   double maxLot=MarketInfo(Symbol(),MODE_MAXLOT);

   lot=MathFloor(lot/step)*step;

   if(lot<minLot)
      lot=minLot;

   if(lot>maxLot)
      lot=maxLot;

   return NormalizeDouble(lot,2);
}

/*
------------------------------------------------------------

Function:
GetPip

Description:
Return pip size.

Parameters:
None.

Returns:
double.

------------------------------------------------------------
*/
double GetPip()
{
   if(Digits==3 || Digits==5)
      return Point*10;

   return Point;
}

/*
------------------------------------------------------------

Function:
IsGoldSymbol

Description:
Check whether current symbol belongs to Gold.

Parameters:
symbol

Returns:
bool.

------------------------------------------------------------
*/
bool IsGoldSymbol(string symbol)
{
   symbol=StringUpper(symbol);

   if(StringFind(symbol,"XAU")>=0)
      return true;

   return false;
}

/*
------------------------------------------------------------

Function:
RefreshEnvironment

Description:
Refresh market information.

Parameters:
None.

Returns:
None.

------------------------------------------------------------
*/
void RefreshEnvironment()
{
   gBid=Bid;

   gAsk=Ask;

   gPip=GetPip();

   gSpread=MarketInfo(Symbol(),MODE_SPREAD);

   if(Digits==3 || Digits==5)
      gSpread/=10.0;

   gIsFiveDigit=(Digits==3 || Digits==5);

   gIsGold=IsGoldSymbol(Symbol());

   gRuntime.lastScan=TimeCurrent();
}


enum ENUM_LOG_LEVEL
{
   LOG_INFO=0,
   LOG_WARNING,
   LOG_ERROR,
   LOG_DEBUG
};

void Log(ENUM_LOG_LEVEL level,string module,string message)
{
   string prefix="INFO";

   switch(level)
   {
      case LOG_WARNING:
         prefix="WARNING";
         break;

      case LOG_ERROR:
         prefix="ERROR";
         break;

      case LOG_DEBUG:
         prefix="DEBUG";
         break;
   }

   Print(
      "[ATS][",
      prefix,
      "][",
      module,
      "] ",
      message
   );
}


//======================================================
// Order Filter
//======================================================

/*
------------------------------------------------------------

Function:
AcceptSymbol

Description:
Validate symbol according to current configuration.

Parameters:
symbol : Order symbol.

Returns:
True if accepted.

------------------------------------------------------------
*/
bool AcceptSymbol(string symbol)
{
   switch(SymbolFilter)
   {
      case SYMBOL_CURRENT:
         return(symbol == Symbol());

      case SYMBOL_ALL:
         return(true);

      case SYMBOL_GOLD_ONLY:
         return(IsGoldSymbol(symbol));
   }

   return(false);
}

/*
------------------------------------------------------------

Function:
AcceptMagic

Description:
Validate magic number.

Parameters:
magic : Order magic.

Returns:
True if accepted.

------------------------------------------------------------
*/
bool AcceptMagic(int magic)
{
   if(!UseMagicNumber)
      return(true);

   return(magic == MagicNumber);
}

/*
------------------------------------------------------------

Function:
AcceptOrder

Description:
Check whether current order should be managed.

Parameters:
None.

Returns:
True if accepted.

------------------------------------------------------------
*/
bool AcceptOrder()
{
   if(OrderType() != OP_BUY && OrderType() != OP_SELL)
      return(false);

   if(!AcceptSymbol(OrderSymbol()))
      return(false);

   if(!AcceptMagic(OrderMagicNumber()))
      return(false);

   return(true);
}


/*
------------------------------------------------------------

Function:
ResetRuntime

Description:
Reset runtime counters.

Parameters:
None.

Returns:
None.

------------------------------------------------------------
*/
void ResetRuntime()
{
   ArrayInitialize(gTrades,0);

   ZeroMemory(gRuntime);
   ZeroMemory(gBuyBasket);
   ZeroMemory(gSellBasket);
}

/*
------------------------------------------------------------

Function:
AddTrade

Description:
Store current selected order.

Parameters:
index : Runtime index.

Returns:
None.

------------------------------------------------------------
*/
void AddTrade(int index)
{
   TradeInfo &t = gTrades[index];

   t.ticket      = OrderTicket();
   t.magic       = OrderMagicNumber();
   t.type        = OrderType();

   t.symbol      = OrderSymbol();
   t.comment     = OrderComment();

   t.lots        = OrderLots();

   t.openPrice   = OrderOpenPrice();

   t.stopLoss    = OrderStopLoss();

   t.takeProfit  = OrderTakeProfit();

   t.openTime    = OrderOpenTime();

   t.profit      = OrderProfit();

   t.swap        = OrderSwap();

   t.commission  = OrderCommission();

   t.netProfit   = t.profit + t.swap + t.commission;

   t.isBuy       = (t.type == OP_BUY);

   t.isSell      = (t.type == OP_SELL);

   t.currentPrice = t.isBuy ? Bid : Ask;

   if(t.isBuy)
      t.pips = (Bid - t.openPrice) / gPip;
   else
      t.pips = (t.openPrice - Ask) / gPip;

   t.isProfit = (t.netProfit > 0.0);

   t.stage = STAGE_NONE;
}

/*
------------------------------------------------------------

Function:
UpdateBasket

Description:
Update basket statistics.

Parameters:
trade : Current trade.

Returns:
None.

------------------------------------------------------------
*/
void UpdateBasket(TradeInfo &trade)
{
   BasketInfo *basket;

   if(trade.isBuy)
      basket = &gBuyBasket;
   else
      basket = &gSellBasket;

   basket.orders++;

   basket.lots += trade.lots;

   basket.totalProfit += trade.netProfit;

   basket.averagePrice += trade.openPrice * trade.lots;
}

/*
------------------------------------------------------------

Function:
FinalizeBasket

Description:
Calculate average basket price.

Parameters:
basket

Returns:
None.

------------------------------------------------------------
*/
void FinalizeBasket(BasketInfo &basket)
{
   if(basket.lots <= 0.0)
      return;

   basket.averagePrice /= basket.lots;
}

/*
------------------------------------------------------------

Function:
ScanOrders

Description:
Scan all opened orders.

Parameters:
None.

Returns:
None.

------------------------------------------------------------
*/
void ScanOrders()
{
   ResetRuntime();

   int index = 0;

   for(int i=OrdersTotal()-1; i>=0; i--)
   {
      if(!OrderSelect(i,SELECT_BY_POS,MODE_TRADES))
         continue;

      if(!AcceptOrder())
         continue;

      if(index >= MAX_ORDERS)
         break;

      AddTrade(index);

      UpdateBasket(gTrades[index]);

      if(gTrades[index].isBuy)
         gRuntime.buyOrders++;
      else
         gRuntime.sellOrders++;

      index++;
   }

   gRuntime.totalOrders = index;

   gRuntime.managedOrders = index;

   FinalizeBasket(gBuyBasket);

   FinalizeBasket(gSellBasket);
}

void OnTick()
{
   RefreshEnvironment();

   ScanOrders();

   UpdatePanel();
}


//======================================================
// Trade Engine
//======================================================

input bool EnableRetryEngine = true;

input int MaxRetry = 5;

input int RetrySleep = 250;

input bool SkipNegativeClose = true;

input double MinProfitToClose = 0.0;

input bool RefreshPriceBeforeTrade = true;

input bool EnableTradeLog = true;

/*
------------------------------------------------------------

Function:
NeedRetry

Description:
Check whether trade error should retry.

Parameters:
errorCode

Returns:
bool

------------------------------------------------------------
*/
bool NeedRetry(int errorCode)
{
   switch(errorCode)
   {
      case ERR_SERVER_BUSY:
      case ERR_TRADE_CONTEXT_BUSY:
      case ERR_OFF_QUOTES:
      case ERR_BROKER_BUSY:
      case ERR_REQUOTE:
      case ERR_PRICE_CHANGED:
      case ERR_TRADE_TIMEOUT:
         return(true);
   }

   return(false);
}

/*
------------------------------------------------------------

Function:
RefreshTradePrice

Description:
Refresh Bid Ask.

Parameters:
None

Returns:
None

------------------------------------------------------------
*/
void RefreshTradePrice()
{
   RefreshRates();

   gBid = Bid;

   gAsk = Ask;
}


/*
------------------------------------------------------------

Function:
CanCloseOrder

Description:
Prevent closing negative order because of slippage.

Parameters:
None

Returns:
bool

------------------------------------------------------------
*/
bool CanCloseOrder()
{
   double profit =
      OrderProfit()
      + OrderSwap()
      + OrderCommission();

   if(!SkipNegativeClose)
      return(true);

   return(profit >= MinProfitToClose);
}

/*
------------------------------------------------------------

Function:
SafeOrderModify

Description:
Modify order with retry.

Parameters:
ticket
openPrice
stopLoss
takeProfit

Returns:
bool

------------------------------------------------------------
*/
bool SafeOrderModify(
   int ticket,
   double openPrice,
   double stopLoss,
   double takeProfit)
{
   int retry = 0;

   while(retry < MaxRetry)
   {
      if(RefreshPriceBeforeTrade)
         RefreshTradePrice();

      if(OrderModify(
            ticket,
            NormalizePrice(openPrice),
            NormalizePrice(stopLoss),
            NormalizePrice(takeProfit),
            0,
            clrNONE))
      {
         gRuntime.modifiedOrders++;

         return(true);
      }

      int error = GetLastError();

      if(!NeedRetry(error))
         return(false);

      Sleep(RetrySleep);

      retry++;
   }

   gRuntime.failedOrders++;

   return(false);
}

/*
------------------------------------------------------------

Function:
SafeOrderClose

Description:
Close order safely.

Parameters:
ticket

Returns:
bool

------------------------------------------------------------
*/
bool SafeOrderClose(int ticket)
{
   if(!OrderSelect(ticket,SELECT_BY_TICKET))
      return(false);

   if(!CanCloseOrder())
      return(false);

   int retry = 0;

   while(retry < MaxRetry)
   {
      if(RefreshPriceBeforeTrade)
         RefreshTradePrice();

      double price =
         (OrderType()==OP_BUY)
         ? Bid
         : Ask;

      if(OrderClose(
            ticket,
            OrderLots(),
            price,
            10,
            clrNONE))
      {
         gRuntime.closedOrders++;

         return(true);
      }

      int error = GetLastError();

      if(!NeedRetry(error))
         return(false);

      Sleep(RetrySleep);

      retry++;
   }

   gRuntime.failedOrders++;

   return(false);
}

/*
------------------------------------------------------------

Function:
SafePartialClose

Description:
Close partial lot.

Parameters:
ticket
lot

Returns:
bool

------------------------------------------------------------
*/
bool SafePartialClose(
   int ticket,
   double closeLot)
{
   if(!OrderSelect(ticket,SELECT_BY_TICKET))
      return(false);

   if(!CanCloseOrder())
      return(false);

   closeLot = NormalizeLot(closeLot);

   int retry = 0;

   while(retry < MaxRetry)
   {
      RefreshTradePrice();

      double price =
         (OrderType()==OP_BUY)
         ? Bid
         : Ask;

      if(OrderClose(
            ticket,
            closeLot,
            price,
            10,
            clrNONE))
      {
         gRuntime.closedOrders++;

         return(true);
      }

      int error = GetLastError();

      if(!NeedRetry(error))
         return(false);

      Sleep(RetrySleep);

      retry++;
   }

   return(false);
}


//======================================================
// Trade Queue
//======================================================

enum ENUM_TRADE_ACTION
{
   ACTION_NONE = 0,
   ACTION_BREAK_EVEN,
   ACTION_PARTIAL_CLOSE,
   ACTION_TRAILING,
   ACTION_CLOSE
};

struct TradeTask
{
   int ticket;

   ENUM_TRADE_ACTION action;

   double stopLoss;

   double takeProfit;

   double closeLots;

   datetime createdTime;

   int retry;

   bool completed;
};

#define MAX_TASKS 1000

TradeTask gTaskQueue[MAX_TASKS];

int gTaskCount = 0;

/*
------------------------------------------------------------

Function:
ResetTaskQueue

Description:
Clear all pending tasks.

Parameters:
None

Returns:
None

------------------------------------------------------------
*/
void ResetTaskQueue()
{
   ArrayInitialize(gTaskQueue,0);

   gTaskCount=0;
}

/*
------------------------------------------------------------

Function:
PushTask

Description:
Add task into queue.

Parameters:
task

Returns:
bool

------------------------------------------------------------
*/
bool PushTask(TradeTask &task)
{
   if(gTaskCount>=MAX_TASKS)
      return(false);

   gTaskQueue[gTaskCount]=task;

   gTaskCount++;

   return(true);
}

bool PushBreakEvenTask(
      int ticket,
      double stopLoss,
      double takeProfit)
{
   TradeTask task;

   ZeroMemory(task);

   task.ticket=ticket;

   task.action=ACTION_BREAK_EVEN;

   task.stopLoss=stopLoss;

   task.takeProfit=takeProfit;

   task.createdTime=TimeCurrent();

   return PushTask(task);
}

bool PushPartialTask(
      int ticket,
      double lots)
{
   TradeTask task;

   ZeroMemory(task);

   task.ticket=ticket;

   task.action=ACTION_PARTIAL_CLOSE;

   task.closeLots=lots;

   task.createdTime=TimeCurrent();

   return PushTask(task);
}

bool PushCloseTask(int ticket)
{
   TradeTask task;

   ZeroMemory(task);

   task.ticket=ticket;

   task.action=ACTION_CLOSE;

   task.createdTime=TimeCurrent();

   return PushTask(task);
}

void ExecuteTradeQueue()
{
   if(gTaskCount<=0)
      return;

   for(int i=0;i<gTaskCount;i++)
   {
      if(gTaskQueue[i].completed)
         continue;

      switch(gTaskQueue[i].action)
      {
         case ACTION_BREAK_EVEN:

            SafeOrderModify(
                  gTaskQueue[i].ticket,
                  OrderOpenPrice(),
                  gTaskQueue[i].stopLoss,
                  gTaskQueue[i].takeProfit);

            break;

         case ACTION_PARTIAL_CLOSE:

            SafePartialClose(
                  gTaskQueue[i].ticket,
                  gTaskQueue[i].closeLots);

            break;

         case ACTION_CLOSE:

            SafeOrderClose(
                  gTaskQueue[i].ticket);

            break;
      }

      gTaskQueue[i].completed=true;

      // Execute only one trade per timer cycle
      break;
   }
}

void OnTimer()
{
   RefreshEnvironment();

   ExecuteTradeQueue();

   UpdatePanel();
}


//======================================================
// Environment
//======================================================

struct BrokerEnvironment
{
   string symbol;

   int digits;

   double point;

   double pip;

   double tickSize;

   double tickValue;

   double spread;

   double stopLevel;

   double freezeLevel;

   double minLot;

   double maxLot;

   double lotStep;

   bool isFiveDigit;

   bool isGold;

   datetime updateTime;
};

BrokerEnvironment gEnv;

/*
------------------------------------------------------------

Function:
CalculatePipSize

Description:
Calculate pip size according to current symbol digits.

Parameters:
None.

Returns:
Pip size.

------------------------------------------------------------
*/
double CalculatePipSize()
{
   if(Digits==3 || Digits==5)
      return Point*10.0;

   return Point;
}


/*
------------------------------------------------------------

Function:
IsGold

Description:
Detect Gold symbol.

Parameters:
symbol

Returns:
True if current symbol is Gold.

------------------------------------------------------------
*/
bool IsGold(string symbol)
{
   symbol=StringUpper(symbol);

   if(StringFind(symbol,"XAU")>=0)
      return true;

   return false;
}


/*
------------------------------------------------------------

Function:
RefreshEnvironment

Description:
Refresh broker environment information.

Parameters:
None.

Returns:
None.

------------------------------------------------------------
*/
void RefreshEnvironment()
{
   RefreshRates();

   gEnv.symbol=Symbol();

   gEnv.digits=Digits;

   gEnv.point=Point;

   gEnv.pip=CalculatePipSize();

   gEnv.tickSize=MarketInfo(Symbol(),MODE_TICKSIZE);

   gEnv.tickValue=MarketInfo(Symbol(),MODE_TICKVALUE);

   gEnv.minLot=MarketInfo(Symbol(),MODE_MINLOT);

   gEnv.maxLot=MarketInfo(Symbol(),MODE_MAXLOT);

   gEnv.lotStep=MarketInfo(Symbol(),MODE_LOTSTEP);

   gEnv.stopLevel=MarketInfo(Symbol(),MODE_STOPLEVEL);

   gEnv.freezeLevel=MarketInfo(Symbol(),MODE_FREEZELEVEL);

   gEnv.spread=MarketInfo(Symbol(),MODE_SPREAD);

   if(Digits==3 || Digits==5)
      gEnv.spread/=10.0;

   gEnv.isFiveDigit=(Digits==3 || Digits==5);

   gEnv.isGold=IsGold(Symbol());

   gEnv.updateTime=TimeCurrent();
}

/*
------------------------------------------------------------

Function:
PriceToPips

Description:
Convert price difference into pips.

Parameters:
priceDifference

Returns:
Pips.

------------------------------------------------------------
*/
double PriceToPips(double priceDifference)
{
   return priceDifference/gEnv.pip;
}

/*
------------------------------------------------------------

Function:
PipsToPrice

Description:
Convert pips into price.

Parameters:
pips

Returns:
Price.

------------------------------------------------------------
*/
double PipsToPrice(double pips)
{
   return pips*gEnv.pip;
}

/*
------------------------------------------------------------

Function:
NormalizePrice

Description:
Normalize price.

Parameters:
price

Returns:
Normalized price.

------------------------------------------------------------
*/
double NormalizePrice(double price)
{
   return NormalizeDouble(price,gEnv.digits);
}

/*
------------------------------------------------------------

Function:
NormalizeLot

Description:
Normalize lot according to broker settings.

Parameters:
lot

Returns:
Normalized lot.

------------------------------------------------------------
*/
double NormalizeLot(double lot)
{
   lot=MathFloor(lot/gEnv.lotStep)*gEnv.lotStep;

   if(lot<gEnv.minLot)
      lot=gEnv.minLot;

   if(lot>gEnv.maxLot)
      lot=gEnv.maxLot;

   return NormalizeDouble(lot,2);
}

//======================================================
// Runtime Order
//======================================================

struct RuntimeOrder
{
   int ticket;

   int magic;

   int type;

   string symbol;

   double lots;

   double openPrice;

   double stopLoss;

   double takeProfit;

   double profit;

   double swap;

   double commission;

   double netProfit;

   double currentPrice;

   double pips;

   datetime openTime;

   bool isBuy;

   bool isSell;

   bool isProfit;
};

#define MAX_RUNTIME_ORDER 1000

RuntimeOrder gOrders[MAX_RUNTIME_ORDER];

int gOrderCount=0;

/*
------------------------------------------------------------

Function:
ResetRuntimeOrders

Description:
Clear runtime order database.

Parameters:
None.

Returns:
None.

------------------------------------------------------------
*/
void ResetRuntimeOrders()
{
   ArrayInitialize(gOrders,0);

   gOrderCount=0;
}

/*
------------------------------------------------------------

Function:
AcceptCurrentOrder

Description:
Check whether selected order should be managed.

Parameters:
None.

Returns:
True if accepted.

------------------------------------------------------------
*/
bool AcceptCurrentOrder()
{
   if(OrderType()!=OP_BUY &&
      OrderType()!=OP_SELL)
      return false;

   if(SymbolFilter==SYMBOL_CURRENT &&
      OrderSymbol()!=Symbol())
      return false;

   if(SymbolFilter==SYMBOL_GOLD_ONLY &&
      !IsGold(OrderSymbol()))
      return false;

   if(UseMagicNumber &&
      OrderMagicNumber()!=MagicNumber)
      return false;

   return true;
}

/*
------------------------------------------------------------

Function:
SaveCurrentOrder

Description:
Copy selected order into runtime database.

Parameters:
index

Returns:
None.

------------------------------------------------------------
*/
void SaveCurrentOrder(int index)
{
   RuntimeOrder &order=gOrders[index];

   order.ticket=OrderTicket();

   order.magic=OrderMagicNumber();

   order.type=OrderType();

   order.symbol=OrderSymbol();

   order.lots=OrderLots();

   order.openPrice=OrderOpenPrice();

   order.stopLoss=OrderStopLoss();

   order.takeProfit=OrderTakeProfit();

   order.profit=OrderProfit();

   order.swap=OrderSwap();

   order.commission=OrderCommission();

   order.netProfit=
      order.profit+
      order.swap+
      order.commission;

   order.openTime=OrderOpenTime();

   order.isBuy=(OrderType()==OP_BUY);

   order.isSell=(OrderType()==OP_SELL);

   order.currentPrice=
      order.isBuy?Bid:Ask;

   if(order.isBuy)
      order.pips=
         PriceToPips(
            Bid-order.openPrice);
   else
      order.pips=
         PriceToPips(
            order.openPrice-Ask);

   order.isProfit=
      (order.netProfit>0);
}

/*
------------------------------------------------------------

Function:
ScanOrders

Description:
Scan all managed orders.

Parameters:
None.

Returns:
None.

------------------------------------------------------------
*/
void ScanOrders()
{
   ResetRuntimeOrders();

   for(int pos=OrdersTotal()-1;
       pos>=0;
       pos--)
   {
      if(!OrderSelect(
            pos,
            SELECT_BY_POS,
            MODE_TRADES))
         continue;

      if(!AcceptCurrentOrder())
         continue;

      if(gOrderCount>=MAX_RUNTIME_ORDER)
         break;

      SaveCurrentOrder(gOrderCount);

      gOrderCount++;
   }
}

/*
------------------------------------------------------------

Function:
FindRuntimeOrder

Description:
Find runtime order by ticket.

Parameters:
ticket

Returns:
Runtime index.

------------------------------------------------------------
*/
int FindRuntimeOrder(int ticket)
{
   for(int i=0;i<gOrderCount;i++)
   {
      if(gOrders[i].ticket==ticket)
         return i;
   }

   return -1;
}

void OnTick()
{
   RefreshEnvironment();

   ScanOrders();

   EvaluateRules();

   UpdateDashboard();
}
