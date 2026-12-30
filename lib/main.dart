import 'package:material_ui/material_ui.dart';

import 'engine/record_storage.dart';
import 'engine/trading_engine.dart';
import 'ui/app_theme.dart';
import 'ui/game_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CryptoWaveApp());
}

/// Root widget for the "KRIPTO BANGA" (Crypto Wave) live-chart arcade trading game.
class CryptoWaveApp extends StatefulWidget {
  const CryptoWaveApp({super.key});

  @override
  State<CryptoWaveApp> createState() => _CryptoWaveAppState();
}

class _CryptoWaveAppState extends State<CryptoWaveApp> {
  late final TradingEngine _engine;

  @override
  void initState() {
    super.initState();
    _engine = TradingEngine(recordStorage: const RecordStorage());
    _engine.loadRecord();
  }

  @override
  void dispose() {
    _engine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'KRIPTO BANGA (Crypto Wave)',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: GameScreen(engine: _engine),
    );
  }
}
