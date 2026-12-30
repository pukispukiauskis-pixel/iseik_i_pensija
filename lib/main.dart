import 'package:material_ui/material_ui.dart';

import 'engine/game_controller.dart';
import 'engine/storage_service.dart';
import 'models/player_profile.dart';
import 'ui/app_theme.dart';
import 'ui/city_game_screen.dart';
import 'ui/setup_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const RetireInTenYearsApp());
}

/// Root widget for the "Išeik į pensiją per 10 žaidimo metų" 2D futuristic city life game.
class RetireInTenYearsApp extends StatefulWidget {
  const RetireInTenYearsApp({
    super.key,
    this.storageService = const StorageService(),
  });

  final StorageService storageService;

  @override
  State<RetireInTenYearsApp> createState() => _RetireInTenYearsAppState();
}

class _RetireInTenYearsAppState extends State<RetireInTenYearsApp> {
  late final GameController _controller;
  bool _isBootstrapping = true;
  bool _hasActiveProfile = false;

  @override
  void initState() {
    super.initState();
    _controller = GameController(
      enableRandomEvents: true,
      autoEmergencyLoan: true,
      storageService: widget.storageService,
    );
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final loaded = await _controller.loadSavedGame();
    if (!mounted) return;
    setState(() {
      _hasActiveProfile = loaded;
      _isBootstrapping = false;
    });
  }

  Future<void> _handleProfileCreated(PlayerProfile profile) async {
    await _controller.startNewGameWithProfile(profile);
    if (!mounted) return;
    setState(() {
      _hasActiveProfile = true;
    });
  }

  void _returnToSetup() {
    if (!mounted) return;
    setState(() {
      _hasActiveProfile = false;
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget home;
    if (_isBootstrapping) {
      home = const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    } else if (_hasActiveProfile) {
      home = CityGameScreen(
        controller: _controller,
        onStartNewGameSetup: _returnToSetup,
      );
    } else {
      home = SetupScreen(
        initialProfile: _controller.player.profile,
        onStartGame: _handleProfileCreated,
      );
    }

    return MaterialApp(
      title: 'Išeik į pensiją per 10 metų',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: home,
    );
  }
}
