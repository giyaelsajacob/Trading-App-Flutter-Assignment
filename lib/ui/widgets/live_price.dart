import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/config.dart';
import '../../core/money.dart';
import '../../domain/quote.dart';
import '../../state/quote_store.dart';
import '../theme.dart';

/// Last traded price of [symbol] that flashes green/red when it moves.
///
/// Subscribes directly to that symbol's [ValueListenable], so a tick for
/// one stock rebuilds only this small widget, never the list around it.
/// The flash is a [FadeTransition] (repaint only, no rebuild) inside a
/// [RepaintBoundary].
class LivePrice extends StatefulWidget {
  const LivePrice(this.symbol, {super.key, this.style, this.flash = true});

  final String symbol;
  final TextStyle? style;
  final bool flash;

  @override
  State<LivePrice> createState() => _LivePriceState();
}

class _LivePriceState extends State<LivePrice>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flash = AnimationController(
    vsync: this,
    duration: kFlashDuration,
    value: 1, // 1 = faded out
  );
  late ValueListenable<Quote> _quote;
  late int _price;
  Tick _move = Tick.flat;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  void _subscribe() {
    _quote = context.read<QuoteStore>().listenable(widget.symbol)
      ..addListener(_onQuote);
    _price = _quote.value.ltpPaise;
  }

  @override
  void didUpdateWidget(LivePrice old) {
    super.didUpdateWidget(old);
    if (old.symbol != widget.symbol) {
      _quote.removeListener(_onQuote);
      _subscribe();
      _flash.value = 1;
    }
  }

  void _onQuote() {
    final q = _quote.value;
    if (q.ltpPaise == _price) return;
    setState(() {
      _move = q.ltpPaise > _price ? Tick.up : Tick.down;
      _price = q.ltpPaise;
    });
    if (widget.flash) _flash.forward(from: 0);
  }

  @override
  void dispose() {
    _quote.removeListener(_onQuote);
    _flash.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = _move == Tick.up ? context.gain : context.loss;
    return RepaintBoundary(
      child: Stack(
        alignment: Alignment.centerRight,
        children: [
          Positioned.fill(
            child: FadeTransition(
              opacity: ReverseAnimation(_flash),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            child: Text(
              formatPrice(_price),
              style: numStyle(context,
                  base: widget.style, weight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

/// Day change `+12.35 (+0.51%)` for [symbol], coloured by sign.
class LiveChange extends StatelessWidget {
  const LiveChange(this.symbol, {super.key, this.style, this.compact = false});

  final String symbol;
  final TextStyle? style;

  /// Put the percentage on its own line.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Quote>(
      valueListenable: context.read<QuoteStore>().listenable(symbol),
      builder: (context, q, _) {
        final s = numStyle(context,
            base: style ?? Theme.of(context).textTheme.bodySmall,
            color: context.signColor(q.changePaise));
        final sep = compact ? '\n' : ' ';
        return Text(
          '${formatChange(q.changePaise)}$sep(${formatBps(q.changeBps)})',
          style: s,
          textAlign: TextAlign.right,
        );
      },
    );
  }
}
