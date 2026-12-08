import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/config.dart';
import '../../state/feed_controller.dart';
import '../theme.dart';

/// Preset rates (ticks per second per stock) offered by the slider.
const List<double> kRatePresets = [0.5, 1, 2, 5, 10, 20];

Future<void> showFeedSettings(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (_) => const FeedSettingsSheet(),
  );
}

/// Debug controls for the mock feed: tick rate, pause, and a live meter.
class FeedSettingsSheet extends StatefulWidget {
  const FeedSettingsSheet({super.key});

  @override
  State<FeedSettingsSheet> createState() => _FeedSettingsSheetState();
}

class _FeedSettingsSheetState extends State<FeedSettingsSheet> {
  Timer? _meter;
  int _lastCount = 0;
  int _measured = 0;

  @override
  void initState() {
    super.initState();
    final feed = context.read<FeedController>().feed;
    _lastCount = feed.emittedCount;
    _meter = Timer.periodic(const Duration(seconds: 1), (_) {
      final now = feed.emittedCount;
      setState(() {
        _measured = now - _lastCount;
        _lastCount = now;
      });
    });
  }

  @override
  void dispose() {
    _meter?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<FeedController>();
    final theme = Theme.of(context);
    var index = kRatePresets.indexOf(c.ticksPerSecondPerStock);
    if (index < 0) index = kRatePresets.indexOf(kDefaultTicksPerSecondPerStock);

    String fmt(double v) =>
        v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Mock feed settings', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Debug tool. The default rate is the constant '
              'kDefaultTicksPerSecondPerStock in lib/core/config.dart.',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text('Tick rate per stock',
                      style: theme.textTheme.bodyMedium),
                ),
                Text(
                  '${fmt(c.ticksPerSecondPerStock)}/s  ·  '
                  '${fmt(c.totalTicksPerSecond)}/s total',
                  style: numStyle(context, weight: FontWeight.w600),
                ),
              ],
            ),
            Slider(
              key: const ValueKey('tickRateSlider'),
              value: index.toDouble(),
              min: 0,
              max: (kRatePresets.length - 1).toDouble(),
              divisions: kRatePresets.length - 1,
              label: '${fmt(kRatePresets[index])}/s',
              onChanged: (v) =>
                  c.ticksPerSecondPerStock = kRatePresets[v.round()],
            ),
            Wrap(
              spacing: 8,
              children: [
                ActionChip(
                  label: const Text('Normal (2/s)'),
                  onPressed: () => c.ticksPerSecondPerStock = 2,
                ),
                ActionChip(
                  avatar: const Icon(Icons.speed, size: 18),
                  label: const Text('Stress (10/s, 100 total)'),
                  onPressed: () => c.ticksPerSecondPerStock = 10,
                ),
              ],
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Pause feed'),
              value: c.isPaused,
              onChanged: c.setPaused,
            ),
            Text(
              'Measured: $_measured ticks in the last second',
              style: numStyle(context,
                  base: theme.textTheme.bodySmall,
                  color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
