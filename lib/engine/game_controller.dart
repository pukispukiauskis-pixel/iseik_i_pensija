import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../data/board_data.dart';
import '../data/city_properties.dart';
import '../data/events_data.dart';
import '../data/initial_assets.dart';
import '../models/models.dart';
import 'futures_engine.dart';
import 'loan_engine.dart';
import 'market_engine.dart';
import 'storage_service.dart';

/// Outcome returned by [GameController.rollDice] describing board movement and tile effects.
class DiceRollResult {
  const DiceRollResult({
    required this.diceValue,
    required this.previousPosition,
    required this.newPosition,
    required this.landedTile,
    required this.passedStart,
    required this.messageLt,
    this.cashDeltaApplied = 0.0,
    this.energyDeltaApplied = 0,
    this.triggeredLifeEvent = false,
  });

  final int diceValue;
  final int previousPosition;
  final int newPosition;
  final BoardTile landedTile;
  final bool passedStart;
  final String messageLt;
  final double cashDeltaApplied;
  final int energyDeltaApplied;
  final bool triggeredLifeEvent;
}

/// Outcome returned when a single AI rival executes its sequential board turn.
class AiTurnResult {
  const AiTurnResult({
    required this.opponent,
    required this.diceValue,
    required this.previousPosition,
    required this.newPosition,
    required this.passedStart,
  });

  final AiOpponent opponent;
  final int diceValue;
  final int previousPosition;
  final int newPosition;
  final bool passedStart;
}

/// Central ChangeNotifier orchestrating game state, trading, loans, events,
/// player activities, burnout penalties, city properties, custom profiles, and auto-save.
class GameController extends ChangeNotifier {
  GameController({
    MarketEngine? marketEngine,
    FuturesEngine? futuresEngine,
    LoanEngine? loanEngine,
    this.storageService,
    List<Asset>? initialAssets,
    List<CityProperty>? cityProperties,
    List<BoardTile>? boardTiles,
    PlayerState? initialPlayer,
    List<GameEvent>? macroEvents,
    List<GameEvent>? lifeEvents,
    this.enableRandomEvents = false,
    this.autoEmergencyLoan = false,
    Random? random,
  })  : _marketEngine = marketEngine ?? MarketEngine(),
        _futuresEngine = futuresEngine ?? const FuturesEngine(),
        _loanEngine = loanEngine ?? const LoanEngine(),
        _assets = List<Asset>.from(initialAssets ?? createInitialAssets()),
        _cityProperties =
            List<CityProperty>.from(cityProperties ?? createCityProperties()),
        _boardTiles = List<BoardTile>.from(boardTiles ?? createBoardTiles()),
        _player = (initialPlayer ?? const PlayerState()).aiOpponents.isEmpty
            ? (initialPlayer ?? const PlayerState()).copyWith(
                aiOpponents: createInitialAiOpponents(
                  targetExpenses:
                      (initialPlayer ?? const PlayerState()).essentialExpenses,
                ),
              )
            : initialPlayer!,
        _macroEvents = List<GameEvent>.from(macroEvents ?? createMacroEvents()),
        _lifeEvents = List<GameEvent>.from(lifeEvents ?? createLifeEvents()),
        _random = random ?? Random();

  /// Annual capital gains tax rate applied in Q4 on positive yearly realized profit.
  static const double capitalGainsTaxRate = 0.15;

  /// Annual essential expenses inflation rate applied in Q4 (+4%).
  static const double annualInflationRate = 0.04;

  /// Discount applied to purchasable city Real Estate & Business buildings during a Crisis.
  static const double crisisPropertyDiscount = 0.20;

  final MarketEngine _marketEngine;
  final FuturesEngine _futuresEngine;
  final LoanEngine _loanEngine;
  final StorageService? storageService;
  final List<CityProperty> _cityProperties;
  final List<BoardTile> _boardTiles;
  final List<GameEvent> _macroEvents;
  final List<GameEvent> _lifeEvents;
  final Random _random;

  /// Whether Macro and Life event cards are drawn automatically every quarter.
  final bool enableRandomEvents;

  /// Whether negative cash automatically draws from the 18% APR Emergency rescue loan (up to 10,000 EUR).
  final bool autoEmergencyLoan;

  List<Asset> _assets;
  PlayerState _player;
  int _positionCounter = 0;
  Future<void> _persistQueue = Future<void>.value();

  PlayerState get player => _player;
  List<Asset> get assets => List<Asset>.unmodifiable(_assets);
  List<CityProperty> get cityProperties => List<CityProperty>.unmodifiable(_cityProperties);
  List<BoardTile> get boardTiles => List<BoardTile>.unmodifiable(_boardTiles);
  BoardTile get currentBoardTile =>
      _boardTiles[_player.boardPosition % _boardTiles.length];
  MarketPhase get marketPhase => _marketEngine.currentPhase;
  MarketEngine get marketEngine => _marketEngine;
  FuturesEngine get futuresEngine => _futuresEngine;
  LoanEngine get loanEngine => _loanEngine;

  /// Builds a serializable snapshot of the complete game state.
  GameSnapshot createSnapshot() {
    return GameSnapshot(
      player: _player,
      assets: List<Asset>.unmodifiable(_assets),
      marketPhase: _marketEngine.currentPhase,
      positionCounter: _positionCounter,
      profile: _player.profile,
      lastCityLocationId: _player.lastCityLocationId,
      boardPosition: _player.boardPosition,
      lastDiceRoll: _player.lastDiceRoll,
      aiOpponents: _player.aiOpponents,
    );
  }

  /// Restores the controller state from a previously saved [GameSnapshot].
  void restoreSnapshot(GameSnapshot snapshot) {
    final restoredAi = snapshot.aiOpponents.isNotEmpty
        ? snapshot.aiOpponents
        : createInitialAiOpponents(
            targetExpenses: snapshot.player.essentialExpenses,
          );
    _player = snapshot.player.copyWith(
      profile: snapshot.profile,
      lastCityLocationId: snapshot.lastCityLocationId,
      boardPosition: snapshot.boardPosition % _boardTiles.length,
      lastDiceRoll: snapshot.lastDiceRoll,
      aiOpponents: restoredAi,
    );
    _assets = List<Asset>.from(snapshot.assets);
    _marketEngine.setPhase(snapshot.marketPhase);
    _positionCounter = snapshot.positionCounter;
    notifyListeners();
  }

  /// Loads any previously saved game from [StorageService] if available.
  Future<bool> loadSavedGame() async {
    final storage = storageService;
    if (storage == null) return false;
    final snapshot = await storage.loadGame();
    if (snapshot == null || snapshot.assets.isEmpty) {
      return false;
    }
    restoreSnapshot(snapshot);
    return true;
  }

  /// Explicitly saves the current game snapshot via [StorageService] in strict FIFO order.
  Future<void> saveGame() {
    final storage = storageService;
    if (storage == null) return Future<void>.value();
    return _enqueuePersist(() => storage.saveGame(createSnapshot()));
  }

  void _triggerAutoSave() {
    final storage = storageService;
    if (storage == null) return;
    unawaited(_enqueuePersist(() => storage.saveGame(createSnapshot())));
  }

  Future<void> _enqueuePersist(Future<void> Function() operation) {
    _persistQueue = _persistQueue
        .catchError((_) {})
        .then((_) => operation());
    return _persistQueue;
  }

  /// Starts a fresh 40-quarter session initialized with a custom [PlayerProfile].
  Future<void> startNewGameWithProfile(PlayerProfile profile) async {
    _positionCounter = 0;
    _marketEngine.setPhase(MarketPhase.bull);
    _assets = createInitialAssets();
    _player = PlayerState(
      profile: profile,
      lastCityLocationId: 'home',
      boardPosition: 0,
      lastDiceRoll: 0,
      aiOpponents: createInitialAiOpponents(
        targetExpenses: profile.quarterlyExpenses,
      ),
      cash: profile.startingCash,
      quarterlySalary: profile.quarterlySalary,
      essentialExpenses: profile.quarterlyExpenses,
    );
    notifyListeners();
    await saveGame();
  }

  /// Generates a single 1–6 die face using the controller's RNG (keeps tests deterministic).
  int generateDiceValue() => 1 + _random.nextInt(6);

  /// Rolls a 1–6 die, moves the player around the 16-tile board (`% 16`),
  /// triggers [nextQuarter] when crossing or landing on tile 0 (STARTAS / ALGA),
  /// applies instant tile effects, optionally advances AI rivals immediately
  /// (set [advanceAiImmediately] to false when animating sequential AI turns in UI),
  /// and auto-saves.
  DiceRollResult? rollDice({
    int? forcedDiceValue,
    List<int>? forcedAiRolls,
    bool advanceAiImmediately = true,
  }) {
    if (_player.isGameOver || _player.hasPendingLifeEvent) return null;

    final tileCount = _boardTiles.length;
    final diceValue = (forcedDiceValue ?? (1 + _random.nextInt(6))).clamp(1, 6);
    final previousPosition = _player.boardPosition;
    final rawPosition = previousPosition + diceValue;
    final passedStart = rawPosition >= tileCount;
    final newPosition = rawPosition % tileCount;
    final landedTile = _boardTiles[newPosition];

    _player = _player.copyWith(
      boardPosition: newPosition,
      lastDiceRoll: diceValue,
    );

    if (passedStart) {
      nextQuarter();
    }

    var cashDelta = 0.0;
    var energyDelta = 0;
    var triggeredLifeEvent = false;
    final notes = <String>[
      'Išridenta $diceValue → ${landedTile.title}',
      if (passedStart) 'Kirtote STARTĄ (+naujas ketvirtis)',
    ];

    if (!_player.isGameOver) {
      switch (landedTile.type) {
        case BoardTileType.restEnergy:
          final prevEnergy = _player.energy;
          final nextEnergy = (prevEnergy + 15).clamp(0, 100);
          energyDelta = nextEnergy - prevEnergy;
          _player = _player.copyWith(energy: nextEnergy);
          notes.add('+15% energijos nemokamai');
        case BoardTileType.taxesExpenses:
          final penalty = _player.cash > 0
              ? min(300.0, _player.cash * 0.05)
              : 0.0;
          if (penalty > 0) {
            cashDelta = -penalty;
            _player = _player.copyWith(cash: _player.cash - penalty);
            notes.add('Išlaidos: -${penalty.toStringAsFixed(0)} €');
          } else {
            notes.add('Išlaidos atidėtos (0 €)');
          }
        case BoardTileType.lifeEvent:
          if (!_player.hasPendingLifeEvent && _lifeEvents.isNotEmpty) {
            final event = _lifeEvents[_random.nextInt(_lifeEvents.length)];
            _player = _player.copyWith(pendingLifeEvent: event);
            triggeredLifeEvent = true;
            notes.add('Naujas gyvenimo įvykis: ${event.title}');
          }
        case BoardTileType.marketNews:
          notes.add('Rinkos fazė: ${marketPhase.displayNameLt}');
        case BoardTileType.startSalary:
        case BoardTileType.cryptoExchange:
        case BoardTileType.stocksEtf:
        case BoardTileType.realEstateBusiness:
        case BoardTileType.futuresLeverage:
        case BoardTileType.bankLoans:
          break;
      }
    }

    if (advanceAiImmediately) {
      final updatedAi = _advanceAiOpponents(forcedAiRolls: forcedAiRolls);
      _player = _player.copyWith(aiOpponents: updatedAi);
    }

    notifyListeners();
    _triggerAutoSave();

    return DiceRollResult(
      diceValue: diceValue,
      previousPosition: previousPosition,
      newPosition: newPosition,
      landedTile: landedTile,
      passedStart: passedStart,
      messageLt: notes.join(' • '),
      cashDeltaApplied: cashDelta,
      energyDeltaApplied: energyDelta,
      triggeredLifeEvent: triggeredLifeEvent,
    );
  }

  /// Executes a single AI rival's turn sequentially (used by animated board UI).
  AiTurnResult? advanceSingleAiOpponent(
    int aiIndex, {
    int? forcedRoll,
  }) {
    if (_player.isGameOver) return null;

    final currentList = _player.aiOpponents.isEmpty
        ? createInitialAiOpponents(targetExpenses: _player.essentialExpenses)
        : _player.aiOpponents;
    if (aiIndex < 0 || aiIndex >= currentList.length) return null;

    final ai = currentList[aiIndex];
    final updatedAi = _stepAiOpponent(ai, forcedRoll: forcedRoll);

    final nextList = List<AiOpponent>.from(currentList);
    nextList[aiIndex] = updatedAi.opponent;
    _player = _player.copyWith(
      aiOpponents: List<AiOpponent>.unmodifiable(nextList),
    );
    notifyListeners();
    _triggerAutoSave();
    return updatedAi;
  }

  List<AiOpponent> _advanceAiOpponents({List<int>? forcedAiRolls}) {
    final currentList = _player.aiOpponents.isEmpty
        ? createInitialAiOpponents(targetExpenses: _player.essentialExpenses)
        : _player.aiOpponents;

    final updated = <AiOpponent>[];
    for (var i = 0; i < currentList.length; i++) {
      final roll = (forcedAiRolls != null && i < forcedAiRolls.length)
          ? forcedAiRolls[i]
          : null;
      updated.add(_stepAiOpponent(currentList[i], forcedRoll: roll).opponent);
    }

    return List<AiOpponent>.unmodifiable(updated);
  }

  AiTurnResult _stepAiOpponent(AiOpponent ai, {int? forcedRoll}) {
    final tileCount = _boardTiles.length;
    final previousPos = ai.boardPosition;
    final roll = (forcedRoll ?? (1 + _random.nextInt(6))).clamp(1, 6);
    final rawPos = previousPos + roll;
    final passedStart = rawPos >= tileCount;
    final newPos = rawPos % tileCount;

    var passiveIncome = ai.passiveIncome;
    var targetExpenses = ai.targetExpenses;
    var completedQuarters = ai.completedQuarters;

    if (passedStart) {
      completedQuarters += 1;
      passiveIncome = max(
        0.0,
        passiveIncome + _computeAiQuarterlyGrowth(ai),
      );
      if (completedQuarters % 4 == 0) {
        targetExpenses *= (1.0 + annualInflationRate);
      }
    }

    final updated = ai.copyWith(
      boardPosition: newPos,
      lastDiceRoll: roll,
      passiveIncome: passiveIncome,
      targetExpenses: targetExpenses,
      completedQuarters: completedQuarters,
    );

    return AiTurnResult(
      opponent: updated,
      diceValue: roll,
      previousPosition: previousPos,
      newPosition: newPos,
      passedStart: passedStart,
    );
  }

  /// Computes balanced quarterly passive income growth scaled to the AI's retirement target
  /// so rivals remain competitive across the full 40-quarter (10-year) horizon.
  double _computeAiQuarterlyGrowth(AiOpponent ai) {
    final rollFactor = _random.nextDouble();
    final targetScale = max(1000.0, ai.targetExpenses);

    switch (ai.riskProfile) {
      case AiRiskProfile.cryptoAggressive:
        // ~4.0% of retirement target baseline; surges in bull runs, pulls back in bear/crisis.
        final base = targetScale * 0.040;
        return switch (marketPhase) {
          MarketPhase.bull => base * (1.35 + rollFactor * 0.85),
          MarketPhase.sideways => base * (0.45 + rollFactor * 0.55),
          MarketPhase.bear => base * (-0.25 + rollFactor * 0.55),
          MarketPhase.crisis => base * (-0.65 + rollFactor * 0.65),
        };
      case AiRiskProfile.etfSteady:
        // ~3.4% of retirement target baseline; compounds steadily across all 40 quarters.
        final base = targetScale * 0.034;
        return switch (marketPhase) {
          MarketPhase.bull => base * (1.10 + rollFactor * 0.45),
          MarketPhase.sideways => base * (0.85 + rollFactor * 0.35),
          MarketPhase.bear => base * (0.45 + rollFactor * 0.30),
          MarketPhase.crisis => base * (0.20 + rollFactor * 0.25),
        };
    }
  }

  /// Persists the player's latest avatar location on the 2D city map.
  void updateCityLocation(String locationId) {
    if (_player.lastCityLocationId == locationId) return;
    _player = _player.copyWith(lastCityLocationId: locationId);
    notifyListeners();
    _triggerAutoSave();
  }

  /// Returns an asset by [id], or null if not found.
  Asset? assetById(String id) {
    for (final asset in _assets) {
      if (asset.id == id) return asset;
    }
    return null;
  }

  /// Returns a purchasable city property by [id], or null if not found.
  CityProperty? propertyById(String id) {
    for (final prop in _cityProperties) {
      if (prop.id == id) return prop;
    }
    return null;
  }

  /// Effective purchase price for a [CityProperty] (20% discount during MarketPhase.crisis).
  double propertyPurchasePrice(CityProperty property) {
    if (marketPhase == MarketPhase.crisis) {
      return property.basePrice * (1.0 - crisisPropertyDiscount);
    }
    return property.basePrice;
  }

  /// Liquidation / resale price for an owned [CityProperty] (90% of current market price).
  double propertySellPrice(CityProperty property) =>
      propertyPurchasePrice(property) * 0.90;

  /// Quarterly passive cashflow generated by owned Real Estate & Business city properties.
  double get quarterlyPropertyIncome =>
      _calculatePropertyIncome(_player.ownedPropertyIds);

  /// Current market value of all owned city properties.
  double get totalPropertiesValue {
    var total = 0.0;
    for (final id in _player.ownedPropertyIds) {
      final prop = propertyById(id);
      if (prop != null) {
        total += propertyPurchasePrice(prop);
      }
    }
    return total;
  }

  /// Current expected quarterly passive income from spot holdings + owned city properties.
  double get quarterlyPassiveIncome =>
      _calculateSpotPassiveIncome(_player.holdings, _assetsById()) +
      quarterlyPropertyIncome;

  /// Current quarterly loan interest across all active loans (`principal * annualRate / 4`).
  double get quarterlyLoanInterest => _loanEngine.calculateQuarterlyInterest(
        loans: _player.loans,
        investmentAnnualRate: _player.investmentLoanAnnualRate,
      );

  /// Total quarterly expenses (essential expenses + loan interest), which defines the retirement bar.
  double get totalQuarterlyExpenses =>
      _player.essentialExpenses + quarterlyLoanInterest;

  /// Ratio of quarterly passive income to total quarterly expenses (uncapped).
  double get freedomRatio {
    final totalExp = totalQuarterlyExpenses;
    if (totalExp <= 0) return 1.0;
    return quarterlyPassiveIncome / totalExp;
  }

  /// Clamped 0.0..1.0 progress towards financial freedom.
  double get freedomProgress => freedomRatio.clamp(0.0, 1.0);

  /// Remaining borrowing limit for a given [LoanType].
  double remainingLoanLimit(LoanType type) =>
      _loanEngine.remainingLimit(_player.loans, type);

  /// Market value of all spot holdings in EUR.
  double get totalSpotValue {
    final map = _assetsById();
    var total = 0.0;
    for (final holding in _player.holdings.values) {
      final asset = map[holding.assetId];
      if (asset != null) {
        total += holding.quantity * asset.price;
      }
    }
    return total;
  }

  /// Sum of current positive isolated equity across all open futures positions.
  double get totalFuturesEquity {
    final map = _assetsById();
    var total = 0.0;
    for (final pos in _player.futuresPositions) {
      final asset = map[pos.assetId];
      if (asset != null) {
        total += max(0.0, pos.equity(asset.price));
      }
    }
    return total;
  }

  /// Total player net worth (cash + spot + futures equity + city properties - loan debt).
  double get netWorth =>
      _player.cash +
      totalSpotValue +
      totalFuturesEquity +
      totalPropertiesValue -
      _player.totalLoanDebt;

  /// Purchases a Real Estate / Business building on the city map (costs 1 action point by default).
  String? buyCityProperty(
    String propertyId, {
    bool consumeActionPoint = true,
  }) {
    if (_player.isGameOver) {
      return 'Žaidimas jau baigėsi.';
    }
    if (_player.hasPendingLifeEvent) {
      return 'Pirmiausia išspręskite aktyvų gyvenimo įvykį.';
    }
    if (consumeActionPoint && _player.actionPoints <= 0) {
      return 'Nebeliko veiksmų taškų šiam ketvirčiui.';
    }

    final property = propertyById(propertyId);
    if (property == null) {
      return 'Pastatas nerastas.';
    }
    if (_player.ownsProperty(propertyId)) {
      return 'Šis pastatas jau priklauso jums.';
    }

    final price = propertyPurchasePrice(property);
    if (price > _player.cash + 1e-6) {
      return 'Nepakanka grynųjų šio pastato įsigijimui.';
    }

    final updatedOwned = List<String>.unmodifiable(
      <String>[..._player.ownedPropertyIds, propertyId],
    );

    _player = _player.copyWith(
      cash: _player.cash - price,
      ownedPropertyIds: updatedOwned,
      actionPoints:
          consumeActionPoint ? _player.actionPoints - 1 : _player.actionPoints,
    );
    notifyListeners();
    _triggerAutoSave();
    return null;
  }

  /// Sells an owned city property back to the market at 90% of its current valuation.
  String? sellCityProperty(
    String propertyId, {
    bool consumeActionPoint = true,
  }) {
    if (_player.isGameOver) {
      return 'Žaidimas jau baigėsi.';
    }
    if (_player.hasPendingLifeEvent) {
      return 'Pirmiausia išspręskite aktyvų gyvenimo įvykį.';
    }
    if (consumeActionPoint && _player.actionPoints <= 0) {
      return 'Nebeliko veiksmų taškų šiam ketvirčiui.';
    }

    final property = propertyById(propertyId);
    if (property == null || !_player.ownsProperty(propertyId)) {
      return 'Šis pastatas jums nepriklauso.';
    }

    final proceeds = propertySellPrice(property);
    final updatedOwned = List<String>.unmodifiable(
      _player.ownedPropertyIds.where((id) => id != propertyId),
    );

    _player = _player.copyWith(
      cash: _player.cash + proceeds,
      ownedPropertyIds: updatedOwned,
      actionPoints:
          consumeActionPoint ? _player.actionPoints - 1 : _player.actionPoints,
    );
    notifyListeners();
    _triggerAutoSave();
    return null;
  }

  /// Checks whether the player can currently execute [actionType].
  bool canPerformPlayerAction(PlayerActionType actionType) {
    if (_player.isGameOver || _player.hasPendingLifeEvent) return false;
    final def = actionType.definition;
    if (_player.actionPoints < def.actionPointCost) return false;
    if (def.requiredCash > _player.cash + 1e-6) return false;
    return true;
  }

  /// Executes one of the 4 quarterly player activities (consuming 1 action point).
  /// Clamps energy strictly within 0..100 and auto-saves state.
  /// Returns null on success or a Lithuanian error message on validation failure.
  String? performPlayerAction(PlayerActionType actionType) {
    if (_player.isGameOver) {
      return 'Žaidimas jau baigėsi.';
    }
    if (_player.hasPendingLifeEvent) {
      return 'Pirmiausia išspręskite aktyvų gyvenimo įvykį.';
    }

    final def = actionType.definition;
    if (_player.actionPoints < def.actionPointCost) {
      return 'Nebeliko veiksmų taškų šiam ketvirčiui.';
    }
    if (def.requiredCash > _player.cash + 1e-6) {
      return 'Nepakanka grynųjų šiai veiklai.';
    }

    final updatedCash = _player.cash + def.cashDelta;
    final updatedEnergy = (_player.energy + def.energyDelta).clamp(0, 100);
    final updatedSalary = _player.quarterlySalary + def.salaryDelta;

    _player = _player.copyWith(
      cash: updatedCash,
      energy: updatedEnergy,
      quarterlySalary: updatedSalary,
      actionPoints: _player.actionPoints - def.actionPointCost,
    );
    notifyListeners();
    _triggerAutoSave();
    return null;
  }

  /// Buys spot units of [assetId] for a given EUR [amountEur].
  /// Returns null on success or a Lithuanian error message on validation failure.
  String? buySpotByAmount({
    required String assetId,
    required double amountEur,
    bool consumeActionPoint = true,
  }) {
    if (amountEur <= 0) {
      return 'Pirkimo suma turi būti didesnė už 0 €.';
    }
    final asset = assetById(assetId);
    if (asset == null) {
      return 'Turtas nerastas.';
    }
    final units = amountEur / asset.price;
    return buySpotUnits(
      assetId: assetId,
      units: units,
      consumeActionPoint: consumeActionPoint,
    );
  }

  /// Buys [units] of spot asset [assetId] at current market price.
  /// Returns null on success or a Lithuanian error message on validation failure.
  String? buySpotUnits({
    required String assetId,
    required double units,
    bool consumeActionPoint = true,
  }) {
    if (_player.isGameOver) {
      return 'Žaidimas jau baigėsi.';
    }
    if (consumeActionPoint && _player.actionPoints <= 0) {
      return 'Nebeliko veiksmų taškų šiam ketvirčiui.';
    }
    if (units <= 0) {
      return 'Kiekis turi būti didesnis už 0.';
    }

    final asset = assetById(assetId);
    if (asset == null) {
      return 'Turtas nerastas.';
    }

    final totalCost = units * asset.price;
    if (totalCost > _player.cash + 1e-6) {
      return 'Nepakanka grynųjų pinigų šiam pirkimui.';
    }

    final updatedHoldings = Map<String, SpotHolding>.from(_player.holdings);
    final existing = updatedHoldings[assetId];
    if (existing == null) {
      updatedHoldings[assetId] = SpotHolding(
        assetId: assetId,
        quantity: units,
        averageBuyPrice: asset.price,
      );
    } else {
      final newQuantity = existing.quantity + units;
      final newAveragePrice =
          ((existing.quantity * existing.averageBuyPrice) + totalCost) /
              newQuantity;
      updatedHoldings[assetId] = existing.copyWith(
        quantity: newQuantity,
        averageBuyPrice: newAveragePrice,
      );
    }

    _player = _player.copyWith(
      cash: _player.cash - totalCost,
      holdings: updatedHoldings,
      actionPoints:
          consumeActionPoint ? _player.actionPoints - 1 : _player.actionPoints,
    );
    notifyListeners();
    _triggerAutoSave();
    return null;
  }

  /// Sells [units] of spot asset [assetId] at current price and records realized profit/loss.
  /// Returns null on success or a Lithuanian error message on validation failure.
  String? sellSpotUnits({
    required String assetId,
    required double units,
    bool consumeActionPoint = true,
  }) {
    if (_player.isGameOver) {
      return 'Žaidimas jau baigėsi.';
    }
    if (consumeActionPoint && _player.actionPoints <= 0) {
      return 'Nebeliko veiksmų taškų šiam ketvirčiui.';
    }
    if (units <= 0) {
      return 'Kiekis turi būti didesnis už 0.';
    }

    final asset = assetById(assetId);
    if (asset == null) {
      return 'Turtas nerastas.';
    }

    final existing = _player.holdings[assetId];
    if (existing == null || existing.quantity <= 0) {
      return 'Neturite šio turto vienetų.';
    }

    final clampedUnits = min(units, existing.quantity);
    final proceeds = clampedUnits * asset.price;
    final realizedPnl = (asset.price - existing.averageBuyPrice) * clampedUnits;

    final updatedHoldings = Map<String, SpotHolding>.from(_player.holdings);
    final remaining = existing.quantity - clampedUnits;
    if (remaining <= 1e-9) {
      updatedHoldings.remove(assetId);
    } else {
      updatedHoldings[assetId] = existing.copyWith(quantity: remaining);
    }

    _player = _player.copyWith(
      cash: _player.cash + proceeds,
      holdings: updatedHoldings,
      yearlyRealizedProfit: _player.yearlyRealizedProfit + realizedPnl,
      actionPoints:
          consumeActionPoint ? _player.actionPoints - 1 : _player.actionPoints,
    );
    notifyListeners();
    _triggerAutoSave();
    return null;
  }

  /// Sells the entire spot holding of [assetId].
  String? sellSpotAll({
    required String assetId,
    bool consumeActionPoint = true,
  }) {
    final qty = _player.quantityOf(assetId);
    if (qty <= 0) {
      return 'Neturite šio turto vienetų.';
    }
    return sellSpotUnits(
      assetId: assetId,
      units: qty,
      consumeActionPoint: consumeActionPoint,
    );
  }

  /// Opens an isolated-margin futures position for [assetId].
  /// Returns null on success or a Lithuanian error message on validation failure.
  String? openFuturesPosition({
    required String assetId,
    required PositionSide side,
    required double margin,
    required int leverage,
    bool consumeActionPoint = true,
  }) {
    if (_player.isGameOver) {
      return 'Žaidimas jau baigėsi.';
    }
    if (consumeActionPoint && _player.actionPoints <= 0) {
      return 'Nebeliko veiksmų taškų šiam ketvirčiui.';
    }
    if (!FuturesEngine.allowedLeverages.contains(leverage)) {
      return 'Nepalaikomas svertas. Galimi: 2x, 3x, 5x, 10x.';
    }
    if (margin <= 0) {
      return 'Marža turi būti didesnė už 0 €.';
    }

    final asset = assetById(assetId);
    if (asset == null) {
      return 'Turtas nerastas.';
    }

    final openFee = _futuresEngine.calculateFee(margin * leverage);
    final totalRequired = margin + openFee;
    if (totalRequired > _player.cash + 1e-6) {
      return 'Nepakanka grynųjų maržai ir 0.06% atidarymo mokesčiui.';
    }

    _positionCounter += 1;
    final openResult = _futuresEngine.openPosition(
      id: 'fut_${_player.currentQuarter}_$_positionCounter',
      asset: asset,
      side: side,
      margin: margin,
      leverage: leverage,
      openedQuarter: _player.currentQuarter,
    );

    final updatedPositions = List<FuturesPosition>.from(_player.futuresPositions)
      ..add(openResult.position);

    _player = _player.copyWith(
      cash: _player.cash - openResult.totalCashRequired,
      futuresPositions: updatedPositions,
      actionPoints:
          consumeActionPoint ? _player.actionPoints - 1 : _player.actionPoints,
    );
    notifyListeners();
    _triggerAutoSave();
    return null;
  }

  /// Closes an active futures position by [positionId] at the asset's current price.
  /// Returns null on success or a Lithuanian error message on validation failure.
  String? closeFuturesPosition({
    required String positionId,
    bool consumeActionPoint = true,
  }) {
    if (_player.isGameOver) {
      return 'Žaidimas jau baigėsi.';
    }
    if (consumeActionPoint && _player.actionPoints <= 0) {
      return 'Nebeliko veiksmų taškų šiam ketvirčiui.';
    }

    final index =
        _player.futuresPositions.indexWhere((pos) => pos.id == positionId);
    if (index == -1) {
      return 'Futures pozicija nerasta.';
    }

    final position = _player.futuresPositions[index];
    final asset = assetById(position.assetId);
    if (asset == null) {
      return 'Susijęs turtas nerastas.';
    }

    final closeResult = _futuresEngine.closePosition(
      position: position,
      closePrice: asset.price,
    );

    final updatedPositions = List<FuturesPosition>.from(_player.futuresPositions)
      ..removeAt(index);

    _player = _player.copyWith(
      cash: _player.cash + closeResult.payout,
      futuresPositions: updatedPositions,
      yearlyRealizedProfit:
          _player.yearlyRealizedProfit + closeResult.realizedPnl,
      actionPoints:
          consumeActionPoint ? _player.actionPoints - 1 : _player.actionPoints,
    );
    notifyListeners();
    _triggerAutoSave();
    return null;
  }

  /// Borrows [amount] from the Bank under [type] (Investment or Emergency) anytime.
  /// Returns null on success or a Lithuanian error message on failure.
  String? borrowLoan({
    required LoanType type,
    required double amount,
  }) {
    if (_player.isGameOver) {
      return 'Žaidimas jau baigėsi.';
    }

    final result = _loanEngine.borrow(
      loans: _player.loans,
      type: type,
      amount: amount,
      investmentAnnualRate: _player.investmentLoanAnnualRate,
    );

    if (!result.isSuccess) {
      return result.error;
    }

    _player = _player.copyWith(
      cash: _player.cash + result.borrowedAmount,
      loans: result.loans,
    );
    notifyListeners();
    _triggerAutoSave();
    return null;
  }

  /// Repays up to [amount] of [type] without penalty.
  /// Returns null on success or a Lithuanian error message on failure.
  String? repayLoan({
    required LoanType type,
    required double amount,
  }) {
    if (_player.isGameOver) {
      return 'Žaidimas jau baigėsi.';
    }
    if (amount <= 0) {
      return 'Grąžinama suma turi būti didesnė už 0 €.';
    }
    if (amount > _player.cash + 1e-6) {
      return 'Nepakanka grynųjų paskolos grąžinimui.';
    }

    final result = _loanEngine.repay(
      loans: _player.loans,
      type: type,
      amount: amount,
    );

    if (!result.isSuccess) {
      return result.error;
    }

    _player = _player.copyWith(
      cash: _player.cash - result.repaidAmount,
      loans: result.loans,
    );
    notifyListeners();
    _triggerAutoSave();
    return null;
  }

  /// Resolves the currently pending Life Event card (simple or choice-based), unlocking "Next Quarter".
  /// Returns null on success or a Lithuanian error message on validation failure.
  String? resolveLifeEvent({String? choiceId}) {
    final pending = _player.pendingLifeEvent;
    if (pending == null) {
      return 'Nėra aktyvaus gyvenimo įvykio.';
    }

    double cashDelta = 0.0;
    double salaryDelta = 0.0;
    double expensesDelta = 0.0;
    int energyDelta = 0;

    if (pending.isChoiceCard) {
      final idx = pending.choices.indexWhere((c) => c.id == choiceId);
      if (idx == -1) {
        return 'Pasirinkite vieną iš galimų sprendimų.';
      }
      final choice = pending.choices[idx];
      cashDelta = choice.cashDelta;
      salaryDelta = choice.salaryDelta;
      expensesDelta = choice.expensesDelta;
      energyDelta = choice.energyDelta;
    } else {
      cashDelta = pending.cashDelta;
      salaryDelta = pending.salaryDelta;
      expensesDelta = pending.expensesDelta;
      energyDelta = pending.energyDelta;
    }

    var cash = _player.cash + cashDelta;
    final salary = max(0.0, _player.quarterlySalary + salaryDelta);
    final expenses = max(0.0, _player.essentialExpenses + expensesDelta);
    final energy = (_player.energy + energyDelta).clamp(0, 100);
    var loans = _player.loans;
    var status = _player.status;
    var reason = _player.gameOverReason;

    // Cover negative cash via emergency rescue loan if enabled.
    if (cash < 0 && autoEmergencyLoan) {
      final rescue = _loanEngine.applyEmergencyRescue(
        loans: loans,
        currentCash: cash,
        investmentAnnualRate: _player.investmentLoanAnnualRate,
      );
      loans = rescue.loans;
      cash = rescue.resultingCash;
    }

    // Check bankruptcy if cash remains negative after exhausting emergency credit & assets.
    if (cash < 0 && status == GameStatus.playing) {
      final assetsMap = _assetsById();
      final sellableAssets = _calculateSpotValue(_player.holdings, assetsMap) +
          _calculateFuturesEquity(_player.futuresPositions, assetsMap) +
          totalPropertiesValue;
      final remainingEmergency =
          _loanEngine.remainingLimit(loans, LoanType.emergency);
      if (autoEmergencyLoan &&
          remainingEmergency <= 1e-6 &&
          sellableAssets < -cash - 1e-6) {
        status = GameStatus.lost;
        reason = GameOverReason.bankruptcy;
      }
    }

    _player = _player.copyWith(
      cash: cash,
      quarterlySalary: salary,
      essentialExpenses: expenses,
      energy: energy,
      loans: loans,
      status: status,
      gameOverReason: reason,
      clearPendingLifeEvent: true,
      lastEvent: pending,
    );
    notifyListeners();
    _triggerAutoSave();
    return null;
  }

  /// Executes the full quarterly turn sequence:
  /// 1. Evaluate burnout (energy < 20% => only 1 AP in the next quarter instead of 3) & Macro card ->
  ///    update loan rates, market phase, prices, priceHistory -> Futures liquidations & funding fees.
  /// 2. Add quarterly salary + passive income (spot + city properties), subtract expenses & loan interest.
  /// 3. If Q4: apply 15% tax on positive yearly realized profit and increase essential expenses by +4%.
  /// 4. Auto-apply Emergency loan if cash < 0 (when enabled) -> check victory (passive >= total expenses)
  ///    or defeat (bankruptcy / quarter 40).
  /// 5. Draw 1 Life Event card (locks nextQuarter until player decides) and auto-save.
  void nextQuarter({
    List<Asset>? customNextAssets,
    MarketPhase? overridePhase,
    GameEvent? forcedMacroEvent,
    GameEvent? forcedLifeEvent,
    GameEvent? forcedEvent,
  }) {
    if (_player.isGameOver || _player.hasPendingLifeEvent) return;

    final resolvedQuarter = _player.currentQuarter;
    final wasQ4 = _player.isQ4;

    // Burnout check based on energy entering the new quarter (< 20% => 1 AP instead of 3).
    final burnoutTriggered = _player.energy < PlayerState.burnoutEnergyThreshold;
    final nextActionPoints = burnoutTriggered
        ? PlayerState.burnoutActionPoints
        : _player.maxActionPoints;

    // Step 1a: Determine Macro event card at the start of the quarter.
    GameEvent? macroEvent = forcedMacroEvent ??
        (forcedEvent != null && forcedEvent.type == EventType.macro
            ? forcedEvent
            : null);
    if (macroEvent == null && enableRandomEvents && _macroEvents.isNotEmpty) {
      macroEvent = _macroEvents[_random.nextInt(_macroEvents.length)];
    }

    // Apply Macro interest rate adjustment to variable Investment loans.
    var investmentRate = _player.investmentLoanAnnualRate;
    var loans = _player.loans;
    if (macroEvent != null && macroEvent.loanRateDelta != 0.0) {
      investmentRate = _loanEngine.adjustInvestmentAnnualRate(
        investmentRate,
        macroEvent.loanRateDelta,
      );
      loans = _loanEngine.syncInvestmentLoanRate(loans, investmentRate);
    }

    // Step 1b: Update market phase, asset prices, wicks, and priceHistory.
    final effectivePhaseOverride = overridePhase ?? macroEvent?.forcedPhase;
    final macroModifiers =
        macroEvent?.assetPriceModifiers ?? const <String, double>{};

    if (customNextAssets != null) {
      final previousById = _assetsById();
      _assets = customNextAssets.map((incoming) {
        final modifier = (macroModifiers[incoming.id] ?? 0.0) +
            (macroModifiers['*'] ?? 0.0);
        final adjustedPrice =
            max(0.01, incoming.price * (1.0 + modifier));
        final adjustedLow =
            max(0.01, min(incoming.quarterLow * (1.0 + modifier), adjustedPrice));
        final adjustedHigh =
            max(incoming.quarterHigh * (1.0 + modifier), adjustedPrice);

        final prevAsset = previousById[incoming.id];
        final baseHistory = prevAsset != null && prevAsset.priceHistory.isNotEmpty
            ? prevAsset.priceHistory
            : (incoming.priceHistory.isNotEmpty
                ? incoming.priceHistory
                : <double>[incoming.previousPrice]);
        final updatedHistory = List<double>.unmodifiable(
          <double>[...baseHistory, adjustedPrice],
        );

        return incoming.copyWith(
          price: adjustedPrice,
          quarterLow: adjustedLow,
          quarterHigh: adjustedHigh,
          priceHistory: updatedHistory,
        );
      }).toList(growable: false);

      if (effectivePhaseOverride != null) {
        _marketEngine.setPhase(effectivePhaseOverride);
      }
    } else {
      _assets = _marketEngine.simulateNextQuarter(
        _assets,
        overridePhase: effectivePhaseOverride,
        macroModifiers: macroModifiers,
      );
    }

    final assetsMap = _assetsById();

    // Step 1c: Evaluate Futures liquidations and apply quarterly funding fees.
    final futuresStep = _futuresEngine.processQuarter(
      positions: _player.futuresPositions,
      assetsById: assetsMap,
    );

    var cash = _player.cash;
    final salary = _player.quarterlySalary;
    var expenses = _player.essentialExpenses;
    var yearlyRealizedProfit =
        _player.yearlyRealizedProfit + futuresStep.realizedPnlFromLiquidations;
    var totalTaxPaid = _player.totalTaxPaid;

    // Step 2: Add quarterly salary + passive income (spot + properties), subtract expenses & loan interest.
    final passiveIncome =
        _calculateSpotPassiveIncome(_player.holdings, assetsMap) +
            _calculatePropertyIncome(_player.ownedPropertyIds);
    final loanInterestPaid = _loanEngine.calculateQuarterlyInterest(
      loans: loans,
      investmentAnnualRate: investmentRate,
    );

    cash += salary + passiveIncome - expenses - loanInterestPaid;

    // Step 3: Q4 annual capital gains tax (15% if > 0) and inflation (+4% essential expenses).
    var taxPaidThisQuarter = 0.0;
    if (wasQ4) {
      if (yearlyRealizedProfit > 0) {
        taxPaidThisQuarter = yearlyRealizedProfit * capitalGainsTaxRate;
        cash -= taxPaidThisQuarter;
        totalTaxPaid += taxPaidThisQuarter;
      }
      yearlyRealizedProfit = 0.0;
      expenses = expenses * (1.0 + annualInflationRate);
    }

    // Step 4a: Auto Emergency rescue loan if cash < 0 (when enabled).
    var emergencyLoanTaken = 0.0;
    if (cash < 0 && autoEmergencyLoan) {
      final rescue = _loanEngine.applyEmergencyRescue(
        loans: loans,
        currentCash: cash,
        investmentAnnualRate: investmentRate,
      );
      loans = rescue.loans;
      emergencyLoanTaken = rescue.borrowedAmount;
      cash = rescue.resultingCash;
    }

    // Step 4b: Check victory or defeat conditions.
    final updatedLoanInterest = _loanEngine.calculateQuarterlyInterest(
      loans: loans,
      investmentAnnualRate: investmentRate,
    );
    final totalExpensesForRetirement = expenses + updatedLoanInterest;

    var status = GameStatus.playing;
    var reason = GameOverReason.none;

    if (passiveIncome >= totalExpensesForRetirement) {
      status = GameStatus.won;
      reason = GameOverReason.financialFreedom;
    } else {
      final updatedSpotValue = _calculateSpotValue(_player.holdings, assetsMap);
      final updatedFuturesEquity = _calculateFuturesEquity(
        futuresStep.survivingPositions,
        assetsMap,
      );
      final sellableAssets =
          updatedSpotValue + updatedFuturesEquity + totalPropertiesValue;
      final updatedLoanDebt =
          loans.fold<double>(0.0, (sum, loan) => sum + loan.principal);
      final liquidatableNetWorth = cash + sellableAssets - updatedLoanDebt;
      final remainingEmergency =
          _loanEngine.remainingLimit(loans, LoanType.emergency);

      final isBankrupt = autoEmergencyLoan
          ? (cash < 0 &&
              remainingEmergency <= 1e-6 &&
              sellableAssets < -cash - 1e-6)
          : (cash < 0 && liquidatableNetWorth < 0);

      if (isBankrupt) {
        status = GameStatus.lost;
        reason = GameOverReason.bankruptcy;
      } else if (resolvedQuarter >= _player.maxQuarters) {
        status = GameStatus.lost;
        reason = GameOverReason.timeExpired;
      }
    }

    // Step 5: Draw 1 Life Event card after cashflow if still playing.
    GameEvent? lifeEvent;
    if (status == GameStatus.playing) {
      lifeEvent = forcedLifeEvent ??
          (forcedEvent != null && forcedEvent.type == EventType.life
              ? forcedEvent
              : null);
      if (lifeEvent == null && enableRandomEvents && _lifeEvents.isNotEmpty) {
        lifeEvent = _lifeEvents[_random.nextInt(_lifeEvents.length)];
      }
    }

    final nextQuarterIndex =
        status == GameStatus.playing ? resolvedQuarter + 1 : resolvedQuarter;

    final summary = QuarterSummary(
      resolvedQuarter: resolvedQuarter,
      marketPhase: _marketEngine.currentPhase,
      salaryReceived: salary,
      passiveIncomeReceived: passiveIncome,
      expensesPaid: wasQ4 ? expenses / (1.0 + annualInflationRate) : expenses,
      loanPaymentsPaid: loanInterestPaid,
      taxPaid: taxPaidThisQuarter,
      fundingFeesPaid: futuresStep.totalFundingFeesCharged,
      liquidatedCount: futuresStep.liquidatedPositions.length,
      inflationApplied: wasQ4,
      emergencyLoanTaken: emergencyLoanTaken,
      burnoutTriggered: burnoutTriggered,
      macroEvent: macroEvent,
      event: lifeEvent,
    );

    _player = _player.copyWith(
      currentQuarter: nextQuarterIndex,
      cash: cash,
      essentialExpenses: expenses,
      actionPoints: nextActionPoints,
      isBurnedOut: burnoutTriggered,
      yearlyRealizedProfit: yearlyRealizedProfit,
      totalTaxPaid: totalTaxPaid,
      investmentLoanAnnualRate: investmentRate,
      futuresPositions: futuresStep.survivingPositions,
      loans: loans,
      status: status,
      gameOverReason: reason,
      currentMacroEvent: macroEvent,
      clearCurrentMacroEvent: macroEvent == null,
      pendingLifeEvent: lifeEvent,
      clearPendingLifeEvent: lifeEvent == null,
      lastQuarterSummary: summary,
    );

    notifyListeners();
    _triggerAutoSave();
  }

  /// Clears saved progress and resets the game back to Year 1 Q1 with fresh state.
  Future<void> resetGame() async {
    _positionCounter = 0;
    _marketEngine.setPhase(MarketPhase.bull);
    _assets = createInitialAssets();
    _player = PlayerState(
      aiOpponents: createInitialAiOpponents(),
    );
    notifyListeners();
    final storage = storageService;
    if (storage != null) {
      await _enqueuePersist(storage.clearSave);
    }
  }

  Map<String, Asset> _assetsById() =>
      {for (final asset in _assets) asset.id: asset};

  double _calculateSpotPassiveIncome(
    Map<String, SpotHolding> holdings,
    Map<String, Asset> assetsMap,
  ) {
    var total = 0.0;
    for (final holding in holdings.values) {
      final asset = assetsMap[holding.assetId];
      if (asset != null) {
        total += holding.quantity * asset.price * asset.quarterlyYield;
      }
    }
    return total;
  }

  double _calculatePropertyIncome(List<String> ownedIds) {
    var total = 0.0;
    for (final id in ownedIds) {
      final prop = propertyById(id);
      if (prop != null) {
        total += prop.quarterlyPassiveIncome;
      }
    }
    return total;
  }

  double _calculateSpotValue(
    Map<String, SpotHolding> holdings,
    Map<String, Asset> assetsMap,
  ) {
    var total = 0.0;
    for (final holding in holdings.values) {
      final asset = assetsMap[holding.assetId];
      if (asset != null) {
        total += holding.quantity * asset.price;
      }
    }
    return total;
  }

  double _calculateFuturesEquity(
    List<FuturesPosition> positions,
    Map<String, Asset> assetsMap,
  ) {
    var total = 0.0;
    for (final pos in positions) {
      final asset = assetsMap[pos.assetId];
      if (asset != null) {
        total += max(0.0, pos.equity(asset.price));
      }
    }
    return total;
  }
}
