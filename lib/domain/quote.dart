import '../core/money.dart';

/// Direction of the last price move, used for the green/red flash.
enum Tick { up, down, flat }

/// An immutable snapshot of one stock's live price. All prices in paise.
class Quote {
  const Quote({
    required this.symbol,
    required this.ltpPaise,
    required this.prevClosePaise,
    this.lastMove = Tick.flat,
    this.seq = 0,
  });

  final String symbol;

  /// Last traded price.
  final int ltpPaise;

  /// Reference price for the day's change.
  final int prevClosePaise;

  /// Direction of the latest move compared with the previously published
  /// quote.
  final Tick lastMove;

  /// Monotonic per-symbol counter, bumped on every published update.
  final int seq;

  int get changePaise => ltpPaise - prevClosePaise;

  /// Change in basis points (1 bp = 0.01 %).
  int get changeBps => percentBps(changePaise, prevClosePaise);

  Quote withPrice(int newLtp) => Quote(
        symbol: symbol,
        ltpPaise: newLtp,
        prevClosePaise: prevClosePaise,
        lastMove: newLtp > ltpPaise
            ? Tick.up
            : newLtp < ltpPaise
                ? Tick.down
                : Tick.flat,
        seq: seq + 1,
      );
}
