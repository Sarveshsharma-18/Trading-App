import 'package:flutter/material.dart';

import 'app.dart';
import 'data/storage/key_value_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Persisted state is read once, synchronously, before the first frame, so
  // no screen ever has to render an empty "loading" state for data that is
  // already on disk.
  final store = await PreferencesStore.open();
  runApp(TradingApp(store: store));
}
