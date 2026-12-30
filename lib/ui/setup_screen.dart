import 'package:material_ui/material_ui.dart';

import '../models/player_profile.dart';
import 'app_theme.dart';
import 'formatters.dart';
import 'widgets/cyber_avatar.dart';

/// Futuristic Cyber/Neon financial profile setup screen shown on first launch or New Game.
class SetupScreen extends StatefulWidget {
  const SetupScreen({
    super.key,
    required this.onStartGame,
    this.initialProfile = const PlayerProfile(),
  });

  final ValueChanged<PlayerProfile> onStartGame;
  final PlayerProfile initialProfile;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _salaryController;
  late final TextEditingController _expensesController;
  late final TextEditingController _cashController;

  late double _monthlySalary;
  late double _monthlyExpenses;
  late double _startingCash;
  late AvatarStyle _avatarStyle;

  @override
  void initState() {
    super.initState();
    final p = widget.initialProfile;
    _monthlySalary = p.monthlySalary.clamp(500.0, 10000.0);
    _monthlyExpenses = p.monthlyExpenses.clamp(300.0, 8000.0);
    _startingCash = p.startingCash;
    _avatarStyle = p.avatarStyle;

    _nameController = TextEditingController(text: p.playerName);
    _salaryController =
        TextEditingController(text: _monthlySalary.toStringAsFixed(0));
    _expensesController =
        TextEditingController(text: _monthlyExpenses.toStringAsFixed(0));
    _cashController =
        TextEditingController(text: _startingCash.toStringAsFixed(0));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _salaryController.dispose();
    _expensesController.dispose();
    _cashController.dispose();
    super.dispose();
  }

  void _updateSalaryFromSlider(double value) {
    final rounded = (value / 50.0).round() * 50.0;
    setState(() {
      _monthlySalary = rounded;
      _salaryController.text = rounded.toStringAsFixed(0);
    });
  }

  void _updateSalaryFromText(String raw) {
    final parsed = double.tryParse(raw.replaceAll(',', '.'));
    if (parsed == null) return;
    setState(() {
      _monthlySalary = parsed.clamp(500.0, 10000.0);
    });
  }

  void _updateExpensesFromSlider(double value) {
    final rounded = (value / 50.0).round() * 50.0;
    setState(() {
      _monthlyExpenses = rounded;
      _expensesController.text = rounded.toStringAsFixed(0);
    });
  }

  void _updateExpensesFromText(String raw) {
    final parsed = double.tryParse(raw.replaceAll(',', '.'));
    if (parsed == null) return;
    setState(() {
      _monthlyExpenses = parsed.clamp(300.0, 8000.0);
    });
  }

  void _updateCashFromText(String raw) {
    final parsed = double.tryParse(raw.replaceAll(',', '.'));
    if (parsed == null) return;
    setState(() {
      _startingCash = parsed.clamp(0.0, 500000.0);
    });
  }

  void _submit() {
    final name = _nameController.text.trim().isEmpty
        ? 'Žaidėjas'
        : _nameController.text.trim();
    final salaryText =
        double.tryParse(_salaryController.text.replaceAll(',', '.'));
    final expensesText =
        double.tryParse(_expensesController.text.replaceAll(',', '.'));
    final cashText = double.tryParse(_cashController.text.replaceAll(',', '.'));

    final profile = PlayerProfile(
      playerName: name,
      monthlySalary: (salaryText ?? _monthlySalary).clamp(500.0, 10000.0),
      monthlyExpenses: (expensesText ?? _monthlyExpenses).clamp(300.0, 8000.0),
      startingCash: (cashText ?? _startingCash).clamp(0.0, 500000.0),
      avatarStyle: _avatarStyle,
    );
    widget.onStartGame(profile);
  }

  @override
  Widget build(BuildContext context) {
    final accent = Color(_avatarStyle.colorHex);
    final quarterlySalary = _monthlySalary * 3.0;
    final quarterlyExpenses = _monthlyExpenses * 3.0;

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _SetupBackdropPainter(accentColor: accent),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 580),
                  child: Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: AppColors.surface.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.55),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.18),
                          blurRadius: 28,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            CyberAvatar(
                              style: _avatarStyle,
                              size: 56,
                              pulse: 0.8,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'IŠEIK Į PENSIJĄ PER 10 METŲ',
                                    style: TextStyle(
                                      color: accent,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1.1,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  const Text(
                                    'Susikurk savo finansinį profilį',
                                    style: TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        TextField(
                          controller: _nameController,
                          decoration: const InputDecoration(
                            labelText: 'Žaidėjo vardas',
                            prefixIcon: Icon(Icons.person_outline_rounded),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Monthly Salary
                        _SliderInputHeader(
                          title: 'Mėnesinis atlyginimas į rankas (€)',
                          highlightText:
                              'Ketvirčio pajamos: ${Formatters.eur(quarterlySalary, decimals: 0)}',
                          highlightColor: AppColors.profit,
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: Slider(
                                value: _monthlySalary,
                                min: 500,
                                max: 10000,
                                divisions: 190,
                                activeColor: AppColors.profit,
                                onChanged: _updateSalaryFromSlider,
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 105,
                              child: TextField(
                                controller: _salaryController,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  suffixText: '€',
                                  isDense: true,
                                ),
                                onChanged: _updateSalaryFromText,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Monthly Expenses
                        _SliderInputHeader(
                          title: 'Mėnesinės būtinosios išlaidos (€)',
                          highlightText:
                              'Pensijos tikslas (pasyvios pajamos): ${Formatters.eur(quarterlyExpenses, decimals: 0)}/ketv.',
                          highlightColor: AppColors.warning,
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: Slider(
                                value: _monthlyExpenses,
                                min: 300,
                                max: 8000,
                                divisions: 154,
                                activeColor: AppColors.warning,
                                onChanged: _updateExpensesFromSlider,
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 105,
                              child: TextField(
                                controller: _expensesController,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  suffixText: '€',
                                  isDense: true,
                                ),
                                onChanged: _updateExpensesFromText,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // Starting cash
                        const Text(
                          'Pradinės santaupos (grynieji €)',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _cashController,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  prefixIcon: Icon(
                                      Icons.account_balance_wallet_outlined),
                                  suffixText: '€',
                                  isDense: true,
                                ),
                                onChanged: _updateCashFromText,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            for (final preset in [2000.0, 5000.0, 10000.0, 20000.0])
                              ActionChip(
                                label:
                                    Text(Formatters.eur(preset, decimals: 0)),
                                onPressed: () {
                                  setState(() {
                                    _startingCash = preset;
                                    _cashController.text =
                                        preset.toStringAsFixed(0);
                                  });
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Neon avatar style
                        const Text(
                          'Personažo spalva / stilius',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final style in AvatarStyle.values)
                              ChoiceChip(
                                avatar: CircleAvatar(
                                  backgroundColor: Color(style.colorHex),
                                  radius: 7,
                                ),
                                label: Text(style.displayNameLt),
                                selected: _avatarStyle == style,
                                selectedColor: Color(style.colorHex)
                                    .withValues(alpha: 0.25),
                                onSelected: (_) =>
                                    setState(() => _avatarStyle = style),
                              ),
                          ],
                        ),
                        const SizedBox(height: 22),

                        SizedBox(
                          height: 52,
                          child: FilledButton.icon(
                            onPressed: _submit,
                            style: FilledButton.styleFrom(
                              backgroundColor: accent,
                              foregroundColor: const Color(0xFF04101A),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: const Icon(Icons.location_city_rounded),
                            label: const Text(
                              'PRADĖTI GYVENIMĄ MIESTE',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SliderInputHeader extends StatelessWidget {
  const _SliderInputHeader({
    required this.title,
    required this.highlightText,
    required this.highlightColor,
  });

  final String title;
  final String highlightText;
  final Color highlightColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          highlightText,
          style: TextStyle(
            color: highlightColor,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _SetupBackdropPainter extends CustomPainter {
  const _SetupBackdropPainter({required this.accentColor});

  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final bgRect = Offset.zero & size;
    canvas.drawRect(
      bgRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF050811),
            const Color(0xFF0B1222),
            accentColor.withValues(alpha: 0.14),
          ],
        ).createShader(bgRect),
    );

    // Subtle cyber horizon grid
    final gridPaint = Paint()
      ..color = accentColor.withValues(alpha: 0.08)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 48) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += 48) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Distant procedural neon skyline silhouette along the bottom
    final skylinePaint = Paint()..color = const Color(0xFF070C17);
    final heights = [90.0, 150.0, 110.0, 195.0, 130.0, 170.0, 95.0, 160.0];
    final buildingW = size.width / heights.length;
    for (var i = 0; i < heights.length; i++) {
      final rect = Rect.fromLTWH(
        i * buildingW,
        size.height - heights[i],
        buildingW - 6,
        heights[i],
      );
      canvas.drawRect(rect, skylinePaint);
      canvas.drawLine(
        Offset(rect.left, rect.top),
        Offset(rect.right, rect.top),
        Paint()
          ..color = accentColor.withValues(alpha: 0.35)
          ..strokeWidth = 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SetupBackdropPainter oldDelegate) =>
      oldDelegate.accentColor != accentColor;
}
