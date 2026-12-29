import 'package:material_ui/material_ui.dart';

import 'engine/game_controller.dart';
import 'engine/storage_service.dart';
import 'ui/app_theme.dart';
import 'ui/dashboard_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const RetireInTenYearsApp());
}

/// Root widget for the "Išeik į pensiją per 10 žaidimo metų" financial board game.
class RetireInTenYearsApp extends StatefulWidget {
  const RetireInTenYearsApp({super.key});

  @override
  State<RetireInTenYearsApp> createState() => _RetireInTenYearsAppState();
}

class _RetireInTenYearsAppState extends State<RetireInTenYearsApp> {
  late final GameController _controller;

  @override
  void initState() {
    super.initState();
    _controller = GameController(
      enableRandomEvents: true,
      autoEmergencyLoan: true,
      storageService: const StorageService(),
    );
    _controller.loadSavedGame();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Išeik į pensiją per 10 metų',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: DashboardScreen(controller: _controller),
    );
  }
}
