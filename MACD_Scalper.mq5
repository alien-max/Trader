#property copyright "Alien"
#property version "1.0"
#property strict

#include <Trade\Trade.mqh>
#include <Trade\PositionInfo.mqh>
#include <Trade\SymbolInfo.mqh>

CTrade trade;
CPositionInfo m_position;
CSymbolInfo m_symbol;

input group "=== General Settings ==="
input double InpLotSize = 0.01;          // اندازه لات
input int InpMaxOpenTrades = 1;         // حداکثر معاملات باز
input ulong InpMagic = 654321;          // شماره مجیک

input group "=== Risk Management ==="
input int InpSL = 300;                  // Stop Loss
input int InpTrailingStart = 200;       // Trailing Start
input int InpTrailingStep = 100;        // Trailing Step

input group "=== Strategy Settings ==="
input int InpFastPeriod = 6;            // دوره تند 
input int InpSlowPeriod = 13;           // دوره کند 

int handleFast, handleSlow;
double fast[], slow[];
datetime lastBarTime = 0;

struct TrailingInfo {
    ulong ticket;
    bool isBuy;
    double entryPrice;
};

TrailingInfo trailingPositions[];

double ToPrice(double points) {
    return points * m_symbol.Point();
}

int CountOpenTrades() {
    int cnt = 0;
    for (int i = 0; i < PositionsTotal(); i++) {
        if (m_position.SelectByIndex(i)) {
            if (m_position.Symbol() == _Symbol && m_position.Magic() == InpMagic)
                cnt++;
        }
    }
    return cnt;
}

void AddTrailingPosition(ulong ticket, bool isBuy, double entryPrice) {
    int size = ArraySize(trailingPositions);
    ArrayResize(trailingPositions, size + 1);

    trailingPositions[size].ticket = ticket;
    trailingPositions[size].isBuy = isBuy;
    trailingPositions[size].entryPrice = entryPrice;

    Print("Trailing Stop Added for Ticket: ", ticket);
}

void RemoveTrailingPosition(ulong ticket) {
    int size = ArraySize(trailingPositions);
    for (int i = 0; i < size; i++) {
        if (trailingPositions[i].ticket == ticket) {
            Print("Removing Trailing Stop for Ticket: ", ticket);
            for (int j = i; j < size - 1; j++)
                trailingPositions[j] = trailingPositions[j + 1];
            ArrayResize(trailingPositions, size - 1);
            return;
        }
    }
}

double GetMinStopDistance() {
    long stopsLevelPoints = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL);
    long freezeLevelPoints = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_FREEZE_LEVEL);
    long safeLevel = MathMax(stopsLevelPoints, freezeLevelPoints);
    return (safeLevel + 2) * m_symbol.Point();
}

void ManageTrailingStop() {
    double minStopDistance = GetMinStopDistance();
    for (int i = ArraySize(trailingPositions) - 1; i >= 0; i--) {
        ulong ticket = trailingPositions[i].ticket;
        if (!m_position.SelectByTicket(ticket)) {
            RemoveTrailingPosition(ticket);
            continue;
        }

        bool isBuy = trailingPositions[i].isBuy;
        double entryPrice = trailingPositions[i].entryPrice;
        double currentSL = m_position.StopLoss();
        double currentPrice, profit;

        if (isBuy) {
            currentPrice = m_symbol.Bid();
            profit = currentPrice - entryPrice;
        } else {
            currentPrice = m_symbol.Ask();
            profit = entryPrice - currentPrice;
        }

        if (profit >= ToPrice(InpTrailingStart)) {
            double newSL = 0;
            bool shouldUpdate = false;

            if (isBuy) {
                newSL = currentPrice - ToPrice(InpTrailingStep);
                if (currentPrice - newSL < minStopDistance) newSL = currentPrice - minStopDistance;
                if (newSL > currentSL) shouldUpdate = true;
            } else {
                newSL = currentPrice + ToPrice(InpTrailingStep);
                if (newSL - currentPrice < minStopDistance) newSL = currentPrice + minStopDistance;
                if (newSL < currentSL || currentSL == 0) shouldUpdate = true;
            }

            if (shouldUpdate) {
                if (trade.PositionModify(ticket, newSL, m_position.TakeProfit())) {
                    Print("Trailing Stop Updated - Ticket: ", ticket, " | Profit: ", profit, " | New SL: ", newSL);
                } else {
                    Print("Trailing FAILED! Error: ", trade.ResultRetcode(), " - ", trade.ResultRetcodeDescription());
                }
            }
        }
    }
}

bool Detection(bool &isBuy) {
    if (CopyBuffer(handleFast, 0, 0, 3, fast) < 3) return false;
    if (CopyBuffer(handleSlow, 0, 0, 3, slow) < 3) return false;

    double fast_prev1 = fast[1];
    double fast_prev2 = fast[2];

    double slow_prev1 = slow[1];
    double slow_prev2 = slow[2];

    double macd_prev1 = fast_prev1 - slow_prev1;
    double macd_prev2 = fast_prev2 - slow_prev2;

    bool bullish = (macd_prev2 < 0) && (macd_prev1 > 0);
    bool bearish = (macd_prev2 > 0) && (macd_prev1 < 0);

    if (bullish) {
        isBuy = true;
        return true;
    }

    if (bearish) {
        isBuy = false;
        return true;
    }

    return false;
}

ENUM_ORDER_TYPE_FILLING GetSupportedFillingMode() {
    uint filling = (uint)SymbolInfoInteger(_Symbol, SYMBOL_FILLING_MODE);
    if ((filling & SYMBOL_FILLING_FOK) == SYMBOL_FILLING_FOK) return ORDER_FILLING_FOK;
    if ((filling & SYMBOL_FILLING_IOC) == SYMBOL_FILLING_IOC) return ORDER_FILLING_IOC;
    return ORDER_FILLING_RETURN;
}

bool SendOrder(bool isBuy) {
    if (CountOpenTrades() >= InpMaxOpenTrades) {
        Print("Max trades reached");
        return false;
    }

    double entryPrice, sl;
    string comment = "Scalper_" + TimeToString(TimeCurrent(), TIME_MINUTES);
    bool result = false;

    if (isBuy) {
        entryPrice = m_symbol.Ask();
        sl = entryPrice - ToPrice(InpSL);
        result = trade.Buy(InpLotSize, _Symbol, entryPrice, sl, 0.0, comment);
    } else {
        entryPrice = m_symbol.Bid();
        sl = entryPrice + ToPrice(InpSL);
        result = trade.Sell(InpLotSize, _Symbol, entryPrice, sl, 0.0, comment);
    }

    if (result) {
        ulong ticket = trade.ResultOrder();
        Sleep(100);
        AddTrailingPosition(ticket, isBuy, entryPrice);

        Print("=== NEW POSITION ===");
        Print("Type: ", (isBuy ? "BUY" : "SELL"));
        Print("Ticket: ", ticket);
        Print("Entry: ", entryPrice, " | SL: ", sl);
    } else {
        Print("ORDER FAILED: ", trade.ResultRetcode(), " - ", trade.ResultRetcodeDescription());
    }

    return result;
}

int OnInit() {
    if (!m_symbol.Name(_Symbol)) {
        Print("Failed to initialize symbol");
        return INIT_FAILED;
    }

    if (!m_symbol.RefreshRates()) {
        Print("Failed to refresh rates");
        return INIT_FAILED;
    }

    handleFast = iMA(_Symbol, _Period, InpFastPeriod, 0, MODE_EMA, PRICE_CLOSE);
    handleSlow = iMA(_Symbol, _Period, InpSlowPeriod, 0, MODE_EMA, PRICE_CLOSE);

    if (handleFast == INVALID_HANDLE || handleSlow == INVALID_HANDLE) {
        Print("Failed to create indicator handle");
        return INIT_FAILED;
    }

    ArraySetAsSeries(fast, true);
    ArraySetAsSeries(slow, true);
    ArrayResize(trailingPositions, 0);

    trade.SetExpertMagicNumber(InpMagic);
    trade.SetDeviationInPoints(30);
    trade.SetTypeFilling(GetSupportedFillingMode());
    trade.LogLevel(LOG_LEVEL_ERRORS);

    Print("Scalper STARTED!");
    Print("Symbol: ", _Symbol, " | Digits: ", m_symbol.Digits(), " | Point: ", m_symbol.Point());
    Print("Lot Size: ", InpLotSize);
    Print("SL: ", DoubleToString(ToPrice(InpSL), m_symbol.Digits()));
    Print("Trailing: ", DoubleToString(ToPrice(InpTrailingStart), m_symbol.Digits()), " start / ", DoubleToString(ToPrice(InpTrailingStep), m_symbol.Digits()), " step");
    Print("Min Stop Distance: ", DoubleToString(GetMinStopDistance(), m_symbol.Digits()));
    Print("Max Positions: ", InpMaxOpenTrades);
    Print("Filling Mode: ", EnumToString(GetSupportedFillingMode()));

    return INIT_SUCCEEDED;
}

void OnDeinit(const int reason) {
    IndicatorRelease(handleFast);
    IndicatorRelease(handleSlow);
    ArrayResize(fast, 0);
    ArrayResize(slow, 0);
    ArrayResize(trailingPositions, 0);
    Print("Scalper STOPPED - Reason: ", reason);
}

void OnTick() {
    if (!m_symbol.RefreshRates()) return;
    ManageTrailingStop();

    datetime currentBarTime = iTime(_Symbol, _Period, 0);
    if (currentBarTime == lastBarTime) return;
    lastBarTime = currentBarTime;

    if (CountOpenTrades() >= InpMaxOpenTrades) return;

    bool isBuy;
    if (Detection(isBuy)) {
        SendOrder(isBuy);
    }
}
