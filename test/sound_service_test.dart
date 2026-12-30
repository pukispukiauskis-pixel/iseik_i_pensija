import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:iseik_i_pensija/engine/trading_engine.dart';
import 'package:iseik_i_pensija/models/models.dart';
import 'package:iseik_i_pensija/services/sound_service.dart';
import 'package:iseik_i_pensija/ui/app_theme.dart';
import 'package:iseik_i_pensija/ui/game_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void _expectValidPcmWav(Uint8List bytes, {required String label}) {
  expect(
    bytes.length,
    greaterThan(ProceduralWavGenerator.wavHeaderSize),
    reason: '$label must contain header + non-empty PCM payload',
  );

  final riff = ascii.decode(bytes.sublist(0, 4));
  final wave = ascii.decode(bytes.sublist(8, 12));
  final fmt = ascii.decode(bytes.sublist(12, 16));
  final dataTag = ascii.decode(bytes.sublist(36, 40));

  expect(riff, 'RIFF', reason: '$label missing RIFF header');
  expect(wave, 'WAVE', reason: '$label missing WAVE format');
  expect(fmt, 'fmt ', reason: '$label missing fmt chunk');
  expect(dataTag, 'data', reason: '$label missing data chunk');

  final view = ByteData.sublistView(bytes);
  final chunkSize = view.getUint32(4, Endian.little);
  final audioFormat = view.getUint16(20, Endian.little);
  final channels = view.getUint16(22, Endian.little);
  final sampleRate = view.getUint32(24, Endian.little);
  final bitsPerSample = view.getUint16(34, Endian.little);
  final dataSize = view.getUint32(40, Endian.little);

  expect(audioFormat, 1, reason: '$label should be PCM format');
  expect(channels, ProceduralWavGenerator.numChannels);
  expect(sampleRate, ProceduralWavGenerator.sampleRate);
  expect(bitsPerSample, ProceduralWavGenerator.bitsPerSample);
  expect(dataSize, greaterThan(0));
  expect(dataSize, bytes.length - ProceduralWavGenerator.wavHeaderSize);
  expect(chunkSize, 36 + dataSize);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ProceduralWavGenerator', () {
    test('generates valid RIFF/WAVE PCM headers and non-zero payloads for all effects', () {
      final tradeOpen = ProceduralWavGenerator.buildTradeOpenWav();
      final profitBase = ProceduralWavGenerator.buildProfitWav(winStreak: 1);
      final profitStreak = ProceduralWavGenerator.buildProfitWav(winStreak: 4);
      final loss = ProceduralWavGenerator.buildLossWav();
      final liquidation = ProceduralWavGenerator.buildLiquidationWav();
      final newsAlert = ProceduralWavGenerator.buildNewsAlertWav();
      final victory = ProceduralWavGenerator.buildVictoryWav();

      _expectValidPcmWav(tradeOpen, label: 'tradeOpen');
      _expectValidPcmWav(profitBase, label: 'profitBase');
      _expectValidPcmWav(profitStreak, label: 'profitStreak');
      _expectValidPcmWav(loss, label: 'loss');
      _expectValidPcmWav(liquidation, label: 'liquidation');
      _expectValidPcmWav(newsAlert, label: 'newsAlert');
      _expectValidPcmWav(victory, label: 'victory');

      // Win streak >= 2 raises chord pitch so PCM bytes differ from base profit sound.
      expect(profitStreak, isNot(equals(profitBase)));
    });
  });

  group('SoundService mute & playback', () {
    test('toggles isMuted, persists via SharedPreferences, and silences playback when muted', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});

      final played = <SoundEffect>[];
      final service = SoundService(
        enablePlatformAudio: false,
        enableHaptics: false,
        onPlayBytesOverride: (effect, wavBytes) async {
          _expectValidPcmWav(wavBytes, label: effect.name);
          played.add(effect);
        },
      );

      expect(service.isMuted, isFalse);

      await service.playTradeOpen();
      await service.playProfit(winStreak: 3);
      expect(played, <SoundEffect>[SoundEffect.tradeOpen, SoundEffect.profit]);

      // Mute and verify persistence + silence
      await service.toggleMute();
      expect(service.isMuted, isTrue);

      await service.playLoss();
      await service.playLiquidation();
      await service.playNewsAlert();
      await service.playVictory();
      expect(played.length, 2);

      // Verify a fresh SoundService loads muted state from SharedPreferences
      final restored = SoundService(
        enablePlatformAudio: false,
        enableHaptics: false,
      );
      await restored.loadMuteState();
      expect(restored.isMuted, isTrue);

      // Unmute and verify persistence updates back to false
      await restored.toggleMute();
      expect(restored.isMuted, isFalse);

      final restoredAgain = SoundService(
        enablePlatformAudio: false,
        enableHaptics: false,
      );
      await restoredAgain.loadMuteState();
      expect(restoredAgain.isMuted, isFalse);

      service.dispose();
      restored.dispose();
      restoredAgain.dispose();
    });
  });

  group('GameScreen sound integration & HUD mute toggle', () {
    testWidgets('plays event sounds and toggles HUD volume icon cleanly', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});

      final played = <SoundEffect>[];
      final soundService = SoundService(
        enablePlatformAudio: false,
        enableHaptics: false,
        onPlayBytesOverride: (effect, _) async {
          played.add(effect);
        },
      );
      final engine = TradingEngine(
        random: Random(7),
        initialBalance: 1000.0,
        initialPrice: 50000.0,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: GameScreen(
            engine: engine,
            soundService: soundService,
            autoStartTicker: false,
            checkUpdatesOnStart: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // HUD starts unmuted with volume_up icon
      expect(find.byIcon(Icons.volume_up), findsOneWidget);
      expect(find.byIcon(Icons.volume_off), findsNothing);

      // Open LONG -> tradeOpen sound
      engine.selectLeverage(5);
      engine.selectBetPercent(0.25);
      engine.openPosition(PositionSide.long);
      await tester.pump();
      expect(played, contains(SoundEffect.tradeOpen));

      // Trigger news event -> newsAlert sound
      engine.triggerMarketEvent(MarketEventType.whaleBuy);
      await tester.pump();
      expect(played, contains(SoundEffect.newsAlert));

      // Close in profit -> profit sound
      engine.applyPriceTick(52000.0);
      engine.closePosition();
      await tester.pump();
      expect(played, contains(SoundEffect.profit));

      // Open & close in loss -> loss sound
      engine.openPosition(PositionSide.long);
      engine.applyPriceTick(51000.0);
      engine.closePosition();
      await tester.pump();
      expect(played, contains(SoundEffect.loss));

      // Isolated liquidation -> liquidation sound
      engine.selectLeverage(20);
      engine.openPosition(PositionSide.long);
      engine.applyPriceTick(48000.0); // > 5% drop at 20x -> liquidated
      await tester.pump();
      expect(played, contains(SoundEffect.liquidation));

      // Tap HUD mute button -> switches to volume_off and mutes service
      await tester.tap(find.byKey(const Key('sound_mute_button')));
      await tester.pumpAndSettle();
      expect(soundService.isMuted, isTrue);
      expect(find.byIcon(Icons.volume_off), findsOneWidget);

      // Clean up pending toast timer
      await tester.pump(const Duration(seconds: 2));
      soundService.dispose();
    });
  });
}
