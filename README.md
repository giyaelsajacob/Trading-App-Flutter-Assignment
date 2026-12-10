# Trading App (Flutter)

A small stock-trading app with **watchlists**, a **live market overview**,
a **Buy/Sell ticket** and **holdings with live P&L**. There is no backend:
prices come from a mock market feed inside the app, and everything
(watchlists, wallet, holdings, orders) is saved on the device.

Stocks: RELIANCE, TCS, INFY, HDFCBANK, ICICIBANK, SBIN, ITC, LT, BHARTIARTL,
AXISBANK.

## Screenshots

| Watchlist | Markets (live flash) | Holdings | Wallet & orders |
| --- | --- | --- | --- |
| ![Watchlist](screenshots/watchlist.png) | ![Markets](screenshots/markets.png) | ![Holdings](screenshots/holdings.png) | ![Wallet and orders](screenshots/wallet.png) |

| Buy ticket | Fractional qty rejected | Insufficient balance | Order confirmation |
| --- | --- | --- | --- |
| ![Ticket](screenshots/ticket.png) | ![Fractional quantity error](screenshots/ticket_error.png) | ![Insufficient balance](screenshots/ticket_insufficient.png) | ![Confirmation](screenshots/confirmation.png) |

| Empty watchlist | Stock picker | Feed settings (tick rate) | Dark mode |
| --- | --- | --- | --- |
| ![Empty watchlist](screenshots/watchlist_empty.png) | ![Stock picker](screenshots/stock_picker.png) | ![Feed settings](screenshots/feed_settings.png) | ![Holdings, dark](screenshots/holdings_dark.png) |

> Captured from the web build in a phone-sized viewport (412×892) while the
> mock feed was running; the green/red boxes are price-change flashes. The
> orders were placed through the app itself. Android renders the same widgets.

## Run it

Requires Flutter **stable** (built with Flutter 3.41 / Dart 3.11). No extra
setup, keys or network access.

```bash
flutter pub get
flutter run            # pick an Android device/emulator, Chrome or Windows
```

Tests and static analysis:

```bash
flutter analyze
flutter test
```

> Low-RAM machines: `android/gradle.properties` already limits the Gradle
> daemon to 2 GB, so Android builds work on an ~6 GB PC.

## Features

| Tab / screen | What it does |
| --- | --- |
| **Watchlist** | Multiple watchlists (create, rename, delete via the ⋮ menu or the "New" chip). Add stocks with the picker, drag the ≡ handle to reorder, swipe left to remove (with Undo). Live LTP, change and change % per row. Tap a row to open the ticket. Saved across restarts. |
| **Markets** | All 10 stocks with LTP, change and change %, flashing green/red on every up/down move. The tune icon opens the feed settings (tick rate, stress preset, pause, measured ticks/s). |
| **Holdings** | Summary (invested, current value, total P&L ₹ and %) above rows with qty, avg cost, LTP, current value and P&L ₹/%. Sort by P&L (default, high→low), P&L low→high, symbol or current value; the order follows the prices as they move. Tap a row to open a Sell ticket. |
| **Ticket** | Market order, Buy or Sell. Live LTP and projected order value. Quantity must be a whole positive number (fractions, negatives and zero are rejected inline). Buy is blocked above the wallet balance, Sell above the held quantity. Submitting executes at the LTP at that moment and opens a confirmation screen. |
| **Wallet & orders** | The balance chip in every app bar opens the wallet balance and the full order history. "Reset demo account" in its menu starts over with ₹10,00,000. |

## Architecture

```
lib/
  main.dart                 bootstrap: open storage, build services, runApp
  app/
    app.dart                MaterialApp, providers, pause feed in background
    services.dart           builds the object graph once (simple DI)
  core/
    config.dart             tunables: tick rate, tick size, start balance…
    money.dart              integer-paise formatting and percentage maths
  domain/                   pure Dart, no Flutter
    stock.dart              the 10 stocks and their reference prices
    quote.dart              immutable live price snapshot
    portfolio_models.dart   Holding, Order, valuation and summary
    order_validation.dart   quantity parsing + buy/sell checks (pure)
    watchlist.dart
  data/
    market/mock_market_feed.dart   the fake exchange feed
    storage/key_value_store.dart   shared_preferences / in-memory storage
    repositories.dart              JSON (de)serialisation, corrupt-data fallback
  state/                    app state, exposed with provider
    quote_store.dart        single source of live prices (per-symbol notifiers)
    feed_controller.dart    tick rate / pause / background handling
    watchlist_store.dart
    portfolio_store.dart    wallet, holdings, orders, order execution
  ui/
    theme.dart              Material 3 theme, gain/loss colours, tabular digits
    widgets/                LivePrice, LiveChange, QuoteRow, feed settings…
    screens/                watchlist, markets, holdings, ticket,
                            confirmation, wallet
test/
  unit/                     money, validation, feed + quote store, portfolio,
                            watchlists, persistence
  widget/                   full-app tests with in-memory storage and a
                            feed driven by the test
```

Dependencies point inwards: `ui → state → data/domain → core`. The domain
layer and the feed are plain Dart and are tested without widgets.

## Design decisions

### Mock feed (`MockMarketFeed`)

* Each tick goes to a random stock (so ticks arrive irregularly, like a real
  feed). The price does a random walk in whole **₹0.05 tick sizes**, with a
  slight pull back to the previous close and a **±10 % circuit band**.
* Volatility is defined per second and scaled by `1/√rate` per tick, so
  raising the tick rate for a stress test does not make prices wilder.
* Timing uses an **accumulator**: a periodic timer passes the real elapsed
  time to `advance(elapsed)`, which emits however many ticks are due. This
  keeps the rate accurate even when the timer fires late, and lets tests
  call `advance` / `emitOne` directly with no real timers.
* The feed is the **only** source of prices. Everything reads them through
  `QuoteStore`, and an order executes at the store's latest price at the
  moment of submit (pending ticks are flushed first).
* The feed is paused while the app is in the background and resumes from
  the last prices.

### Rebuild strategy

* `QuoteStore` holds one `ValueNotifier<Quote>` **per symbol**. Price cells
  (`LivePrice`, `LiveChange`) listen to their own symbol only, so a tick for
  TCS rebuilds the two small TCS text widgets and nothing else: no
  `setState` on a list, no rebuild of rows or screens.
* **Coalescing to frame rate:** incoming ticks only write "latest price for
  this symbol" into a small pending map. The first tick in a frame schedules
  one flush with `SchedulerBinding.scheduleFrameCallback`; the flush
  publishes all pending prices at once. 200 ticks/s therefore costs at most
  one update per symbol per frame (tested: 100 ticks per frame → exactly one
  publish per frame).
* The green/red flash is a `FadeTransition` inside a `RepaintBoundary`: it
  animates by repainting a tiny box, without rebuilding.
* Rows are keyed by symbol (`ValueKey(symbol)`) so drag-reordering never
  mixes up which row listens to which stock.
* Holdings need several prices at once (totals, sorting), so that screen
  listens to `QuoteStore.revision` (bumped once per flush) and computes rows
  and the summary from **one snapshot**. That is why the summary always
  equals the sum of the rows. Values refresh every frame with new prices;
  the **row order** is recomputed at most once a second
  (`kHoldingsResortInterval`) so the list does not shuffle many times a
  second while still following price moves.

### Money handling

* All money is an **`int` number of paise** (₹1 = 100 paise): prices,
  balances, order values, cost basis and P&L. Integer add/subtract/multiply
  is exact, so there is no floating-point drift (no `0.30000000000000004`).
* Percentages are integer **basis points** (`percentBps`), rounded half away
  from zero, and formatted as `+1.23%`.
* A holding stores its **total invested amount**, not a rounded average
  price. Average cost is derived for display. Buying adds the exact order
  value; a partial sell keeps the average cost by keeping the proportional
  cost of the remaining shares (rounded to the nearest paisa); selling
  everything removes the holding.
* Quantities are capped at 10,00,000 per order so `qty × price` always stays
  in the exact-integer range on every platform (including the web).
* Formatting uses Indian digit grouping (₹12,34,567.89) and tabular figures
  so columns of numbers don't jiggle as they change.

### Persistence and errors

* `shared_preferences` stores two JSON documents (watchlists, portfolio).
  If saved data is unreadable it is ignored and the app starts fresh instead
  of crashing; unknown or duplicate symbols in saved watchlists are dropped.
* Orders are re-validated against the latest price at submit, so a price
  that moved between rendering and tapping can never overdraw the wallet.
  Rejections are shown inline on the ticket.
* Watchlist names are validated (not empty, ≤ 30 characters, unique).

## Changing the tick rate

* **Default (constant):** `kDefaultTicksPerSecondPerStock` in
  [`lib/core/config.dart`](lib/core/config.dart) (default `2.0`, i.e.
  ~20 ticks/s across 10 stocks).
* **At runtime (debug setting):** Markets tab → tune icon (top right) →
  slider from 0.5 to 20 ticks/s per stock (5 to 200 ticks/s in total), a
  **Stress** preset (10/s per stock = 100/s total), a pause switch and a
  live "measured ticks per second" read-out.
