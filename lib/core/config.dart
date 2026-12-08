/// App-wide tunables. Change these to adjust the mock market.
library;

/// Default number of price ticks per second **per stock** produced by the
/// mock feed. With 10 stocks, 2.0 means ~20 ticks/second in total.
///
/// It can also be changed at runtime from Markets > tune icon
/// (the "Feed settings" debug sheet).
const double kDefaultTicksPerSecondPerStock = 2.0;

/// Lower / upper bounds of the runtime tick-rate slider (per stock).
const double kMinTicksPerSecondPerStock = 0.5;
const double kMaxTicksPerSecondPerStock = 20.0;

/// Price moves are in multiples of this (NSE tick size is ₹0.05).
const int kTickSizePaise = 5;

/// Prices are kept inside ±this fraction of the previous close, like an
/// exchange circuit band.
const double kCircuitBand = 0.10;

/// Starting wallet balance for a fresh install: ₹10,00,000.
const int kStartingBalancePaise = 100000000;

/// How long the green/red flash on a price change lasts.
const Duration kFlashDuration = Duration(milliseconds: 450);

/// Holdings are re-valued on every price update, but rows are re-ordered at
/// most this often so the list does not jump around many times a second.
const Duration kHoldingsResortInterval = Duration(seconds: 1);
