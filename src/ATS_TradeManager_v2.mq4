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
