import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../engine/game_controller.dart';
import '../../models/models.dart';
import '../app_theme.dart';
import '../formatters.dart';
import 'cyber_avatar.dart';

/// Virtual coordinate definition for an interactive location on the 2D neon city map.
class CityLocationSpec {
  const CityLocationSpec({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.rect,
    required this.avatarAnchor,
    required this.accentColor,
    required this.archetype,
    this.propertyId,
  });

  final String id;
  final String title;
  final String subtitle;

  /// Bounding box in virtual city coordinates (1120 x 640).
  final Rect rect;

  /// Street position where the player's glowing avatar stands when visiting.
  final Offset avatarAnchor;

  final Color accentColor;
  final CityBuildingArchetype archetype;

  /// Non-null when this building belongs to the purchasable NT & Business district.
  final String? propertyId;
}

/// Procedural silhouette archetypes rendered by [_BuildingSilhouettePainter].
enum CityBuildingArchetype {
  home,
  office,
  academy,
  bank,
  park,
  rentalApartment,
  cafe,
  solarPlant,
  officeTower,
}

/// All 9 interactive nodes across the 6 city districts (5 core + 4 purchasable NT/Business buildings).
const List<CityLocationSpec> kCityLocations = <CityLocationSpec>[
  CityLocationSpec(
    id: 'home',
    title: 'Tavo Butas',
    subtitle: 'Namai ir Terminalas',
    rect: Rect.fromLTWH(70, 56, 190, 128),
    avatarAnchor: Offset(165, 212),
    accentColor: Color(0xFF38BDF8),
    archetype: CityBuildingArchetype.home,
  ),
  CityLocationSpec(
    id: 'office',
    title: 'Biuras',
    subtitle: 'Darbas +1 000 €',
    rect: Rect.fromLTWH(345, 42, 200, 142),
    avatarAnchor: Offset(445, 212),
    accentColor: Color(0xFF60A5FA),
    archetype: CityBuildingArchetype.office,
  ),
  CityLocationSpec(
    id: 'academy',
    title: 'Akademija',
    subtitle: 'Mokymai +350 €/ketv.',
    rect: Rect.fromLTWH(625, 52, 195, 132),
    avatarAnchor: Offset(722, 212),
    accentColor: Color(0xFFA855F7),
    archetype: CityBuildingArchetype.academy,
  ),
  CityLocationSpec(
    id: 'park',
    title: 'Parkas / Sportas',
    subtitle: 'Poilsis +35% Energ.',
    rect: Rect.fromLTWH(885, 58, 180, 126),
    avatarAnchor: Offset(975, 212),
    accentColor: Color(0xFF22C55E),
    archetype: CityBuildingArchetype.park,
  ),
  CityLocationSpec(
    id: 'bank',
    title: 'Bankas',
    subtitle: 'Paskolos ir Kreditas',
    rect: Rect.fromLTWH(70, 275, 195, 132),
    avatarAnchor: Offset(168, 438),
    accentColor: Color(0xFFF59E0B),
    archetype: CityBuildingArchetype.bank,
  ),
  // NT & Business District (4 purchasable buildings)
  CityLocationSpec(
    id: 'prop_rental_apt',
    title: 'Nuomojamas butas',
    subtitle: 'NT Rajonas',
    rect: Rect.fromLTWH(325, 420, 175, 132),
    avatarAnchor: Offset(412, 392),
    accentColor: Color(0xFF64748B),
    archetype: CityBuildingArchetype.rentalApartment,
    propertyId: 'prop_rental_apt',
  ),
  CityLocationSpec(
    id: 'prop_neon_cafe',
    title: 'Kavinė „Neon“',
    subtitle: 'Verslo Rajonas',
    rect: Rect.fromLTWH(520, 420, 175, 132),
    avatarAnchor: Offset(608, 392),
    accentColor: Color(0xFF64748B),
    archetype: CityBuildingArchetype.cafe,
    propertyId: 'prop_neon_cafe',
  ),
  CityLocationSpec(
    id: 'prop_solar_plant',
    title: 'Saulės elektrinė',
    subtitle: 'Energijos Parkas',
    rect: Rect.fromLTWH(715, 420, 175, 132),
    avatarAnchor: Offset(802, 392),
    accentColor: Color(0xFF64748B),
    archetype: CityBuildingArchetype.solarPlant,
    propertyId: 'prop_solar_plant',
  ),
  CityLocationSpec(
    id: 'prop_office_tower',
    title: 'Verslo centras',
    subtitle: 'NT Flagmanas',
    rect: Rect.fromLTWH(910, 405, 175, 147),
    avatarAnchor: Offset(998, 392),
    accentColor: Color(0xFF64748B),
    archetype: CityBuildingArchetype.officeTower,
    propertyId: 'prop_office_tower',
  ),
];

/// Interactive 2D Cyber/Neon City map with procedural buildings, dynamic MarketPhase
/// atmosphere/weather, and an AnimatedPositioned glowing player avatar.
class CityMapCanvas extends StatefulWidget {
  const CityMapCanvas({
    super.key,
    required this.controller,
    required this.activeLocationId,
    required this.onLocationSelected,
  });

  static const double worldWidth = 1120.0;
  static const double worldHeight = 620.0;

  final GameController controller;
  final String activeLocationId;
  final ValueChanged<CityLocationSpec> onLocationSelected;

  @override
  State<CityMapCanvas> createState() => _CityMapCanvasState();
}

class _CityMapCanvasState extends State<CityMapCanvas>
    with SingleTickerProviderStateMixin {
  late final AnimationController _atmosphereController;

  @override
  void initState() {
    super.initState();
    _atmosphereController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
  }

  @override
  void dispose() {
    _atmosphereController.dispose();
    super.dispose();
  }

  CityLocationSpec _findLocation(String id) {
    for (final loc in kCityLocations) {
      if (loc.id == id) return loc;
    }
    return kCityLocations.first;
  }

  @override
  Widget build(BuildContext context) {
    final player = widget.controller.player;
    final phase = widget.controller.marketPhase;
    final avatarSpec = _findLocation(widget.activeLocationId);
    final playerNeon = Color(player.profile.avatarStyle.colorHex);

    final mapStack = SizedBox(
      width: CityMapCanvas.worldWidth,
      height: CityMapCanvas.worldHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Procedural sky, cyber roads, and dynamic MarketPhase particles/rain
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _atmosphereController,
              builder: (context, _) {
                return CustomPaint(
                  painter: _CityWorldPainter(
                    phase: phase,
                    progress: _atmosphereController.value,
                  ),
                );
              },
            ),
          ),

          // Interactive buildings
          for (final spec in kCityLocations)
            Positioned.fromRect(
              rect: spec.rect,
              child: _CityBuildingNode(
                spec: spec,
                controller: widget.controller,
                isActive: spec.id == widget.activeLocationId,
                playerNeonColor: playerNeon,
                onTap: () => widget.onLocationSelected(spec),
              ),
            ),

          // Smoothly walking glowing neon player avatar
          AnimatedPositioned(
            duration: const Duration(milliseconds: 520),
            curve: Curves.easeInOutCubic,
            left: avatarSpec.avatarAnchor.dx - 34,
            top: avatarSpec.avatarAnchor.dy - 46,
            width: 68,
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _atmosphereController,
                builder: (context, _) {
                  final pulse =
                      0.5 + 0.5 * sin(_atmosphereController.value * 2 * pi);
                  return CyberAvatar(
                    style: player.profile.avatarStyle,
                    size: 46,
                    label: player.profile.playerName,
                    pulse: pulse,
                  );
                },
              ),
            ),
          ),

          // Subtle rain overlay in front of buildings during MarketPhase.crisis
          if (phase == MarketPhase.crisis)
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _atmosphereController,
                  builder: (context, _) {
                    return CustomPaint(
                      painter: _CrisisRainOverlayPainter(
                        progress: _atmosphereController.value,
                      ),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 760;

        if (!isCompact) {
          return InteractiveViewer(
            minScale: 0.75,
            maxScale: 1.8,
            boundaryMargin: const EdgeInsets.all(40),
            child: Center(
              child: FittedBox(
                fit: BoxFit.contain,
                child: mapStack,
              ),
            ),
          );
        }

        // On compact mobile screens allow free touch panning & zooming across the neon city.
        return InteractiveViewer(
          constrained: false,
          minScale: 0.42,
          maxScale: 1.6,
          boundaryMargin: const EdgeInsets.all(36),
          child: mapStack,
        );
      },
    );
  }
}

class _CityBuildingNode extends StatelessWidget {
  const _CityBuildingNode({
    required this.spec,
    required this.controller,
    required this.isActive,
    required this.playerNeonColor,
    required this.onTap,
  });

  final CityLocationSpec spec;
  final GameController controller;
  final bool isActive;
  final Color playerNeonColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final property = spec.propertyId != null
        ? controller.propertyById(spec.propertyId!)
        : null;
    final isOwnedProperty =
        property != null && controller.player.ownsProperty(property.id);
    final isCrisis = controller.marketPhase == MarketPhase.crisis;
    final showCrisisDiscount =
        property != null && !isOwnedProperty && isCrisis;

    final effectiveAccent = isOwnedProperty
        ? playerNeonColor
        : (showCrisisDiscount ? AppColors.loss : spec.accentColor);

    final subtitleText = property != null
        ? (isOwnedProperty
            ? '+${Formatters.eur(property.quarterlyPassiveIncome, decimals: 0)}/ketv.'
            : Formatters.eur(
                controller.propertyPurchasePrice(property),
                decimals: 0,
              ))
        : spec.subtitle;

    return Tooltip(
      message: '${spec.title} – $subtitleText',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _BuildingSilhouettePainter(
                    archetype: spec.archetype,
                    accentColor: effectiveAccent,
                    isActive: isActive,
                    isOwned: isOwnedProperty,
                    isCrisis: isCrisis,
                  ),
                ),
              ),

              // Ownership badge above owned Real Estate / Business building
              if (isOwnedProperty)
                Positioned(
                  top: -12,
                  right: 6,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: playerNeonColor,
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                          color: playerNeonColor.withValues(alpha: 0.6),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: const Text(
                      '★ TAVO',
                      style: TextStyle(
                        color: Color(0xFF04101A),
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),

              // Crisis -20% discount tag above unowned properties
              if (showCrisisDiscount)
                Positioned(
                  top: -12,
                  right: 6,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.loss,
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.loss.withValues(alpha: 0.65),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: const Text(
                      '-20% KRIZĖ',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),

              // Floating neon label along the base of the building
              Positioned(
                left: 6,
                right: 6,
                bottom: 6,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xE6090E19),
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: effectiveAccent.withValues(
                        alpha: isActive ? 0.95 : 0.6,
                      ),
                      width: isActive ? 1.6 : 1.0,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        spec.title,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        subtitleText,
                        style: TextStyle(
                          color: isOwnedProperty
                              ? AppColors.profit
                              : effectiveAccent,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CityWorldPainter extends CustomPainter {
  const _CityWorldPainter({
    required this.phase,
    required this.progress,
  });

  final MarketPhase phase;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // 1. Dynamic MarketPhase background gradient
    final (topColor, midColor, glowColor) = switch (phase) {
      MarketPhase.bull => (
          const Color(0xFF041418),
          const Color(0xFF082026),
          const Color(0xFF22C55E),
        ),
      MarketPhase.sideways => (
          const Color(0xFF070C17),
          const Color(0xFF0E1729),
          const Color(0xFF38BDF8),
        ),
      MarketPhase.bear => (
          const Color(0xFF10131F),
          const Color(0xFF1D171C),
          const Color(0xFFF59E0B),
        ),
      MarketPhase.crisis => (
          const Color(0xFF0A060C),
          const Color(0xFF1B0B14),
          const Color(0xFFEF4444),
        ),
    };

    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [topColor, midColor, const Color(0xFF070B13)],
        ).createShader(rect),
    );

    // Horizon radial atmosphere glow
    canvas.drawCircle(
      Offset(size.width * 0.5, size.height * 0.25),
      size.width * 0.45,
      Paint()
        ..shader = RadialGradient(
          colors: [
            glowColor.withValues(alpha: phase == MarketPhase.bull ? 0.22 : 0.14),
            Colors.transparent,
          ],
        ).createShader(
          Rect.fromCircle(
            center: Offset(size.width * 0.5, size.height * 0.25),
            radius: size.width * 0.45,
          ),
        ),
    );

    // 2. Subtle neon city grid
    final gridPaint = Paint()
      ..color = glowColor.withValues(alpha: 0.06)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 56) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += 56) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // 3. Procedural glowing neon road network connecting all 6 districts
    final roadFill = Paint()
      ..color = const Color(0xFF121A2A)
      ..style = PaintingStyle.fill;
    final roadEdge = Paint()
      ..color = glowColor.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    // Upper horizontal avenue (y = 194..236)
    final upperAve = RRect.fromRectAndRadius(
      const Rect.fromLTWH(38, 194, 1044, 42),
      const Radius.circular(14),
    );
    // Lower horizontal avenue (y = 374..412)
    final lowerAve = RRect.fromRectAndRadius(
      const Rect.fromLTWH(130, 374, 945, 38),
      const Radius.circular(14),
    );
    // Left vertical connector (Home -> Bank -> Lower Ave)
    final leftConnector = RRect.fromRectAndRadius(
      const Rect.fromLTWH(146, 214, 42, 240),
      const Radius.circular(12),
    );
    // Center vertical boulevard
    final centerConnector = RRect.fromRectAndRadius(
      const Rect.fromLTWH(424, 214, 42, 180),
      const Radius.circular(12),
    );
    // Right vertical boulevard
    final rightConnector = RRect.fromRectAndRadius(
      const Rect.fromLTWH(782, 214, 42, 180),
      const Radius.circular(12),
    );

    for (final road in [
      leftConnector,
      centerConnector,
      rightConnector,
      upperAve,
      lowerAve,
    ]) {
      canvas.drawRRect(road, roadFill);
      canvas.drawRRect(road, roadEdge);
    }

    // Animated dashed neon lane stripes along avenues
    final dashPaint = Paint()
      ..color = glowColor.withValues(alpha: 0.55)
      ..strokeWidth = 2.0;
    final dashOffset = (progress * 44) % 44;
    for (double x = 50 + dashOffset; x < 1055; x += 44) {
      canvas.drawLine(Offset(x, 215), Offset(x + 18, 215), dashPaint);
    }
    for (double x = 150 + (44 - dashOffset); x < 1055; x += 44) {
      canvas.drawLine(Offset(x, 393), Offset(x + 18, 393), dashPaint);
    }

    // NT & Business District zone highlight frame
    final ntZone = RRect.fromRectAndRadius(
      const Rect.fromLTWH(306, 366, 796, 206),
      const Radius.circular(18),
    );
    canvas.drawRRect(
      ntZone,
      Paint()
        ..color = glowColor.withValues(alpha: 0.05)
        ..style = PaintingStyle.fill,
    );
    canvas.drawRRect(
      ntZone,
      Paint()
        ..color = glowColor.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // 4. Phase-specific ambient particles
    if (phase == MarketPhase.bull) {
      // Rising neon green/cyan particles
      final particlePaint = Paint();
      for (var i = 0; i < 36; i++) {
        final seedX = ((i * 97 + 41) % 1080) + 20.0;
        final speed = 0.7 + (i % 4) * 0.25;
        final y = size.height - ((progress * speed + i * 0.13) % 1.0) * size.height;
        final r = 2.0 + (i % 3) * 1.1;
        particlePaint.color = (i.isEven ? AppColors.profit : AppColors.accent)
            .withValues(alpha: 0.55);
        canvas.drawCircle(Offset(seedX, y), r, particlePaint);
      }
    } else if (phase == MarketPhase.bear) {
      // Slow downward amber/blue embers
      final particlePaint = Paint();
      for (var i = 0; i < 24; i++) {
        final seedX = ((i * 113 + 29) % 1080) + 20.0;
        final y = ((progress * 0.6 + i * 0.17) % 1.0) * size.height;
        particlePaint.color = AppColors.warning.withValues(alpha: 0.32);
        canvas.drawCircle(Offset(seedX, y), 2.2, particlePaint);
      }
    } else if (phase == MarketPhase.sideways) {
      // Calm twinkling night stars/lights
      final starPaint = Paint();
      for (var i = 0; i < 28; i++) {
        final seedX = ((i * 131 + 17) % 1080) + 20.0;
        final seedY = ((i * 67 + 23) % 580) + 18.0;
        final alpha = 0.18 + 0.32 * (0.5 + 0.5 * sin((progress * 2 * pi) + i));
        starPaint.color = AppColors.accent.withValues(alpha: alpha);
        canvas.drawCircle(Offset(seedX, seedY), 1.8, starPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CityWorldPainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.progress != progress;
}

class _CrisisRainOverlayPainter extends CustomPainter {
  const _CrisisRainOverlayPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final rainPaint = Paint()
      ..color = const Color(0xFF93C5FD).withValues(alpha: 0.34)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < 70; i++) {
      final baseX = ((i * 83 + 19) % 1120).toDouble();
      final speed = 2.0 + (i % 3) * 0.7;
      final t = (progress * speed + i * 0.09) % 1.0;
      final y = t * (size.height + 40) - 20;
      final x = (baseX - t * 90) % size.width;
      canvas.drawLine(Offset(x, y), Offset(x - 6, y + 18), rainPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _CrisisRainOverlayPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _BuildingSilhouettePainter extends CustomPainter {
  const _BuildingSilhouettePainter({
    required this.archetype,
    required this.accentColor,
    required this.isActive,
    required this.isOwned,
    required this.isCrisis,
  });

  final CityBuildingArchetype archetype;
  final Color accentColor;
  final bool isActive;
  final bool isOwned;
  final bool isCrisis;

  @override
  void paint(Canvas canvas, Size size) {
    final padRect = Rect.fromLTWH(4, 10, size.width - 8, size.height - 16);

    // Ambient neon ground glow
    if (isActive || isOwned) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(padRect, const Radius.circular(14)),
        Paint()
          ..color = accentColor.withValues(alpha: isOwned ? 0.24 : 0.16)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      );
    }

    // Building body silhouette
    final bodyFill = Paint()
      ..color = isOwned
          ? Color.lerp(const Color(0xFF101928), accentColor, 0.14)!
          : const Color(0xFF0F1726);
    final outlinePaint = Paint()
      ..color = accentColor.withValues(alpha: isActive || isOwned ? 0.95 : 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = isActive || isOwned ? 2.2 : 1.4;

    final bodyRect = Rect.fromLTWH(
      size.width * 0.12,
      size.height * 0.16,
      size.width * 0.76,
      size.height * 0.56,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(bodyRect, const Radius.circular(10)),
      bodyFill,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(bodyRect, const Radius.circular(10)),
      outlinePaint,
    );

    // Rooftop neon accent details by archetype
    final neonPaint = Paint()
      ..color = accentColor
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    switch (archetype) {
      case CityBuildingArchetype.home:
        // Sloped cyber roof + antenna
        final roof = Path()
          ..moveTo(bodyRect.left + 8, bodyRect.top)
          ..lineTo(size.width * 0.5, 4)
          ..lineTo(bodyRect.right - 8, bodyRect.top)
          ..close();
        canvas.drawPath(roof, bodyFill);
        canvas.drawPath(roof, neonPaint);
      case CityBuildingArchetype.office:
      case CityBuildingArchetype.officeTower:
        // Stepped skyscraper crown + spire
        final crown = Rect.fromLTWH(
          bodyRect.left + bodyRect.width * 0.22,
          bodyRect.top - 12,
          bodyRect.width * 0.56,
          12,
        );
        canvas.drawRect(crown, bodyFill);
        canvas.drawRect(crown, neonPaint);
        canvas.drawLine(
          Offset(size.width * 0.5, crown.top),
          Offset(size.width * 0.5, 2),
          neonPaint,
        );
      case CityBuildingArchetype.academy:
        // Futuristic glowing dome
        final domeRect = Rect.fromCenter(
          center: Offset(size.width * 0.5, bodyRect.top + 2),
          width: bodyRect.width * 0.62,
          height: 26,
        );
        canvas.drawArc(domeRect, pi, pi, false, neonPaint);
      case CityBuildingArchetype.bank:
        // Pediment roof + vertical vault pillars
        final pediment = Path()
          ..moveTo(bodyRect.left - 4, bodyRect.top)
          ..lineTo(size.width * 0.5, 4)
          ..lineTo(bodyRect.right + 4, bodyRect.top)
          ..close();
        canvas.drawPath(pediment, bodyFill);
        canvas.drawPath(pediment, neonPaint);
      case CityBuildingArchetype.park:
        // Glowing bioluminescent trees
        final treePaint = Paint()
          ..color = accentColor.withValues(alpha: 0.26);
        canvas.drawCircle(
            Offset(size.width * 0.30, bodyRect.top + 8), 14, treePaint);
        canvas.drawCircle(
            Offset(size.width * 0.50, bodyRect.top + 2), 18, treePaint);
        canvas.drawCircle(
            Offset(size.width * 0.70, bodyRect.top + 8), 14, treePaint);
        canvas.drawCircle(
            Offset(size.width * 0.50, bodyRect.top + 2), 18, neonPaint);
      case CityBuildingArchetype.solarPlant:
        // Angled glowing solar panels across roof
        for (var i = 0; i < 3; i++) {
          final px = bodyRect.left + 12 + i * (bodyRect.width * 0.28);
          canvas.drawLine(
            Offset(px, bodyRect.top + 2),
            Offset(px + 22, bodyRect.top - 10),
            neonPaint,
          );
        }
      case CityBuildingArchetype.cafe:
        // Neon awning canopy
        canvas.drawLine(
          Offset(bodyRect.left - 4, bodyRect.top + 10),
          Offset(bodyRect.right + 4, bodyRect.top + 10),
          Paint()
            ..color = accentColor
            ..strokeWidth = 3.0,
        );
      case CityBuildingArchetype.rentalApartment:
        // Balcony neon lines
        canvas.drawLine(
          Offset(bodyRect.left + 10, bodyRect.top - 6),
          Offset(bodyRect.right - 10, bodyRect.top - 6),
          neonPaint,
        );
    }

    // Glowing cyber windows grid
    final winPaint = Paint()
      ..color = accentColor.withValues(alpha: isCrisis && !isOwned ? 0.28 : 0.65);
    const cols = 4;
    const rows = 2;
    final cellW = (bodyRect.width - 24) / cols;
    final cellH = (bodyRect.height - 20) / rows;
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final wx = bodyRect.left + 12 + c * cellW + 4;
        final wy = bodyRect.top + 10 + r * cellH + 3;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(wx, wy, max(4, cellW - 8), max(4, cellH - 8)),
            const Radius.circular(2),
          ),
          winPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BuildingSilhouettePainter oldDelegate) =>
      oldDelegate.accentColor != accentColor ||
      oldDelegate.isActive != isActive ||
      oldDelegate.isOwned != isOwned ||
      oldDelegate.isCrisis != isCrisis;
}
