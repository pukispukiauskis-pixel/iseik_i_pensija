import 'package:material_ui/material_ui.dart';

import 'engine/run_controller.dart';
import 'ui/app_theme.dart';
import 'ui/game_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BlackSwanApp());
}

/// Root widget for the "JUODOJI GULBĖ" (Black Swan) financial roguelite card game.
class BlackSwanApp extends StatefulWidget {
  const BlackSwanApp({super.key});

  @override
  State<BlackSwanApp> createState() => _BlackSwanAppState();
}

class _BlackSwanAppState extends State<BlackSwanApp> {
  late final RunController _controller;

  @override
  void initState() {
    super.initState();
    _controller = RunController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'JUODOJI GULBĖ (Black Swan)',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: GameScreen(controller: _controller),
    );
  }
}
