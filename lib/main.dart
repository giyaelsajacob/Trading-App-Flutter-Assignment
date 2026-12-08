import 'package:flutter/material.dart';

import 'app/app.dart';
import 'app/services.dart';
import 'data/storage/key_value_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await SharedPrefsKeyValueStore.create();
  runApp(TradingApp(services: AppServices.create(storage)));
}
