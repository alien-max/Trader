# MT5 Scalper Experts

A small collection of MetaTrader 5 Expert Advisors, each trading a single, simple indicator signal. They share the same trade-management code and differ only in entry logic.

> **⚠️ Educational and testing purposes only.**
> These EAs are learning and experimentation material. They are **not** optimized, not validated, and **not recommended for live trading**. Trading carries a high risk of loss. Use a demo account or the Strategy Tester only. Nothing here is financial advice, and no profitability is claimed or implied.

## Experts

| File | Indicator | Entry logic | Key defaults |
|---|---|---|---|
| `EMA_Scalper.mq5` | Two EMAs | Buy when the fast EMA crosses above the slow EMA, sell on the opposite cross | 21 / 200 |
| `MACD_Scalper.mq5` | EMA difference (MACD-style) | Buy when fast EMA minus slow EMA crosses above zero, sell on a cross below | 6 / 13 |
| `RSI_Scalper.mq5` | RSI | Buy when RSI crosses back up through the lower band, sell when it crosses back down through the upper band | period 14, bands 30 / 70 |
| `STC-Scalper.mq5` | Stochastic Oscillator | Same band re-cross as RSI, plus a check that %K is moving in the trade direction | K 7, D 3, slowing 1, bands 20 / 80 |
| `UOS_Scalper.mq5` | Ultimate Oscillator | Band re-cross, filtered by a minimum change between bars | periods 3 / 14 / 20, bands 30 / 70 |
| `WPR_Scalper.mq5` | Williams %R | Band re-cross plus a direction check | period 9, bands -90 / -10 |

## Shared behavior

- Signals are evaluated once per new bar, on already-closed bars.
- Market orders with a fixed stop loss and no take profit.
- Position limited by `InpMaxOpenTrades` (default 1), identified by magic number.
- Trailing stop that activates after a set profit and follows price by a fixed step.
- All distances (`InpSL`, `InpTrailingStart`, `InpTrailingStep`) are in **points**.
- Filling mode is chosen automatically from what the symbol supports.

## Inputs

| Input | Meaning |
|---|---|
| `InpLotSize` | Position size (defaults to 0.01 or 0.1 depending on the file, so check before running) |
| `InpMaxOpenTrades` | Maximum simultaneous positions |
| `InpMagic` | Magic number (the same in every file, so change it if you run several EAs on one account) |
| `InpSL` | Stop loss in points |
| `InpTrailingStart` / `InpTrailingStep` | Profit needed to start trailing, and trailing distance |
| Indicator inputs | Periods and bands specific to each strategy |

## Usage

1. Copy the `.mq5` files into `MQL5/Experts/` in your MT5 data folder.
2. Compile them in MetaEditor.
3. Run them in the **Strategy Tester** or on a **demo account**.

`UOS_Scalper.mq5` loads the `Examples\Ultimate_Oscillator` indicator that ships with MT5, so it needs to be available in your terminal.

## Limitations

- No spread, volatility, session, or trend filters.
- Fixed point-based stops that don't adapt to the symbol or market conditions.
- No position sizing based on risk.
- Parameters are illustrative defaults and have not been tuned or tested out of sample.
