import 'package:flutter/foundation.dart';

import '../data/market/mock_market_feed.dart';

/// Runtime control of the mock feed: tick rate, user pause, and pausing
/// while the app is in the background (saves battery; on resume the feed
/// simply carries on from the last prices).
class FeedController extends ChangeNotifier {
  FeedController(this.feed, {bool autoStart = true}) : _userPaused = !autoStart {
    if (autoStart) feed.start();
  }

  final MockMarketFeed feed;
  bool _userPaused;
  bool _appInBackground = false;

  bool get isPaused => _userPaused;
  double get ticksPerSecondPerStock => feed.ticksPerSecondPerStock;
  double get totalTicksPerSecond => feed.totalTicksPerSecond;

  set ticksPerSecondPerStock(double value) {
    feed.ticksPerSecondPerStock = value;
    notifyListeners();
  }

  void setPaused(bool paused) {
    _userPaused = paused;
    _apply();
    notifyListeners();
  }

  void setAppInBackground(bool background) {
    _appInBackground = background;
    _apply();
  }

  void _apply() {
    if (_userPaused || _appInBackground) {
      feed.stop();
    } else {
      feed.start();
    }
  }
}
