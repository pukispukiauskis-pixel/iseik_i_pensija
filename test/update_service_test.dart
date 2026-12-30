import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iseik_i_pensija/engine/trading_engine.dart';
import 'package:iseik_i_pensija/services/update_service.dart';
import 'package:iseik_i_pensija/ui/app_theme.dart';
import 'package:iseik_i_pensija/ui/game_screen.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('isNewerVersion', () {
    test('compares semantic versions accurately with and without leading v', () {
      expect(isNewerVersion('2.2.0', '2.3.0'), isTrue);
      expect(isNewerVersion('2.2.0', '2.10.0'), isTrue);
      expect(isNewerVersion('2.2.0', '2.2.0'), isFalse);
      expect(isNewerVersion('2.3.0', '2.2.0'), isFalse);

      // Leading "v" prefix combinations
      expect(isNewerVersion('v2.2.0', 'v2.3.0'), isTrue);
      expect(isNewerVersion('2.2.0', 'v2.10.0'), isTrue);
      expect(isNewerVersion('v2.2.0', '2.2.0'), isFalse);
      expect(isNewerVersion('v2.3.0', '2.2.0'), isFalse);

      // Major & build metadata handling
      expect(isNewerVersion('2.9.9+1', 'v3.0.0'), isTrue);
      expect(isNewerVersion('2.2.0+5', 'v2.2.0'), isFalse);
    });
  });

  group('UpdateService', () {
    test('returns UpdateInfo when GitHub API reports a newer release', () async {
      final mockClient = MockClient((request) async {
        expect(
          request.url.toString(),
          'https://api.github.com/repos/pukispukiauskis-pixel/iseik_i_pensija/releases/latest',
        );
        return http.Response(
          jsonEncode(<String, dynamic>{
            'tag_name': 'v2.3.0',
            'html_url':
                'https://github.com/pukispukiauskis-pixel/iseik_i_pensija/releases/tag/v2.3.0',
            'body': 'Naujos funkcijos ir greitesnis grafikas.',
          }),
          200,
        );
      });

      final service = UpdateService(
        client: mockClient,
        currentVersionProvider: () async => '2.2.0',
      );

      final info = await service.checkForUpdate();
      expect(info, isNotNull);
      expect(info!.currentVersion, '2.2.0');
      expect(info.latestVersion, '2.3.0');
      expect(info.releaseUrl, contains('releases/tag/v2.3.0'));
      expect(info.releaseNotes, contains('Naujos funkcijos'));
    });

    test('returns null when already on latest version or API fails silently', () async {
      final sameClient = MockClient((_) async {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'tag_name': 'v2.2.0',
            'html_url': 'https://github.com/example/release',
            'body': '',
          }),
          200,
        );
      });

      final sameService = UpdateService(
        client: sameClient,
        currentVersionProvider: () async => '2.2.0',
      );
      expect(await sameService.checkForUpdate(), isNull);

      final errorClient = MockClient((_) async => throw Exception('Offline'));
      final errorService = UpdateService(
        client: errorClient,
        currentVersionProvider: () async => '2.2.0',
      );
      expect(await errorService.checkForUpdate(), isNull);
    });
  });

  group('UpdateDialog integration', () {
    testWidgets('GameScreen shows update dialog once on startup when newer version is found',
        (WidgetTester tester) async {
      final mockClient = MockClient((_) async {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'tag_name': 'v2.3.0',
            'html_url':
                'https://github.com/pukispukiauskis-pixel/iseik_i_pensija/releases/tag/v2.3.0',
            'body': 'Pagerintas našumas.',
          }),
          200,
          headers: const <String, String>{
            'content-type': 'application/json; charset=utf-8',
          },
        );
      });

      final service = UpdateService(
        client: mockClient,
        currentVersionProvider: () async => '2.2.0',
      );

      final engine = TradingEngine(random: Random(1));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: GameScreen(
            engine: engine,
            autoStartTicker: false,
            checkUpdatesOnStart: true,
            updateService: service,
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Yra naujas atnaujinimas!'), findsOneWidget);
      expect(find.text('v2.2.0'), findsOneWidget);
      expect(find.text('v2.3.0'), findsOneWidget);
      expect(find.text('Atsisiųsti'), findsOneWidget);
      expect(find.text('Vėliau'), findsOneWidget);

      await tester.tap(find.text('Vėliau'));
      await tester.pumpAndSettle();
      expect(find.text('Yra naujas atnaujinimas!'), findsNothing);
    });
  });
}
