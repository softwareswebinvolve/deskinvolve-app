import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/deskinvolve/about.dart';
import 'package:flutter_hbb/deskinvolve/install_view.dart';
import 'package:flutter_hbb/deskinvolve/look.dart';
import 'package:flutter_hbb/deskinvolve/words.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screens.dart';

/// The install page on Windows: ready, installing, failed, the options and both links.
void main() {
  setUpAll(loadFonts);

  final calls = <String>[];
  setUp(calls.clear);

  Widget view({
    InstallStage stage = InstallStage.ready,
    bool runOnce = true,
    bool busy = false,
    bool desktop = true,
  }) =>
      InstallView(
        stage: stage,
        busy: busy,
        folder: r'C:\Program Files\DeskInvolve',
        desktopShortcut: desktop,
        startMenu: true,
        onDesktopShortcut: (v) => calls.add('desktop $v'),
        onStartMenu: (v) => calls.add('startmenu $v'),
        onInstall: () => calls.add('install'),
        onRunOnce: runOnce ? () => calls.add('run once') : null,
        onLicence: () => calls.add('licence'),
        onPrivacy: () => calls.add('privacy'),
      );

  Future<void> page(
    WidgetTester tester,
    Widget child, {
    bool hindi = false,
    double textScale = 1,
    Size size = const Size(800, 560),
  }) =>
      show(tester, child, size: size, hindi: hindi, textScale: textScale);

  Finder byKey(String key) => find.byKey(Key(key));

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.ensureVisible(byKey(key));
    await tester.tap(byKey(key));
    await tester.pump();
  }

  testWidgets('ready: one Install button, the shortcut on, nothing more',
      (tester) async {
    await page(tester, view());
    expect(find.text('Install DeskInvolve'), findsOneWidget);
    expect(find.text('Ready to open next time, without a new download.'),
        findsOneWidget);
    expect(find.byType(ElevatedButton), findsOneWidget);
    expect(find.byType(OutlinedButton), findsNothing);
    expect(find.byKey(const Key('install-progress')), findsNothing);
    expect(byKey('start-menu'), findsNothing);
    expect(find.textContaining('Program Files'), findsNothing);
    expect(
      find.descendant(
          of: byKey('desktop-shortcut'),
          matching: find.byIcon(Icons.check_box)),
      findsOneWidget,
    );
    await tap(tester, 'install');
    await tap(tester, 'run-once');
    await tap(tester, 'desktop-shortcut');
    expect(calls, ['install', 'run once', 'desktop false']);
    final theme = Theme.of(tester.element(byKey('install')));
    expect(theme.brightness, Brightness.light);
  });

  testWidgets('no "run once" where there is nothing to run', (tester) async {
    await page(tester, view(runOnce: false));
    expect(byKey('run-once'), findsNothing);
  });

  testWidgets('options: the folder and the Start menu', (tester) async {
    await page(tester, view());
    await tap(tester, 'options');
    expect(find.text(r'C:\Program Files\DeskInvolve'), findsOneWidget);
    await tap(tester, 'start-menu');
    expect(calls, ['startmenu false']);
    await tap(tester, 'options');
    expect(byKey('start-menu'), findsNothing);
  });

  testWidgets('boxes, arrow and words stand in line', (tester) async {
    for (final hindi in [false, true]) {
      await tester.pumpWidget(const SizedBox());
      await page(tester, view(), hindi: hindi);
      final words = Words(hindi);
      await tap(tester, 'options');
      final rows = {
        'desktop-shortcut': words.desktopShortcut,
        'options': words.options,
        'start-menu': words.startMenuShortcut,
      };
      final icons = <double>{};
      final texts = <double>{tester.getRect(find.text(words.folder)).left};
      for (final entry in rows.entries) {
        final icon = tester.getRect(
            find.descendant(of: byKey(entry.key), matching: find.byType(Icon)));
        final text = tester.getRect(find.text(entry.value));
        icons.add(icon.left);
        texts.add(text.left);
        expect(text.left - icon.right, 8, reason: entry.key);
      }
      expect(icons, hasLength(1));
      expect(texts, hasLength(1));
      expect(find.byType(SelectableText), findsNothing);
    }
  });

  test('what is asked of the core, and when it fails', () async {
    final asked = <String>[];
    Future<bool> ask(bool startMenu, bool desktop, bool printer,
            {bool fails = false}) =>
        askToInstall(
          (options) async {
            asked.add(options);
            if (fails) throw 'no';
          },
          startMenu: startMenu,
          desktopShortcut: desktop,
          printer: printer,
        );

    expect(await ask(true, true, true), isTrue);
    expect(await ask(false, true, false), isTrue);
    expect(await ask(true, false, false), isTrue);
    expect(await ask(false, false, false), isTrue);
    expect(asked,
        [' startmenu desktopicon printer', ' desktopicon', ' startmenu', '']);
    expect(await ask(true, true, false, fails: true), isFalse);
  });

  testWidgets('installing: the same card with a progress line', (tester) async {
    await page(tester, view(stage: InstallStage.installing));
    expect(find.text('Install DeskInvolve'), findsOneWidget);
    expect(byKey('install-progress'), findsOneWidget);
    expect(byKey('install'), findsNothing);
    expect(byKey('run-once'), findsNothing);
    expect(byKey('options'), findsNothing);
  });

  testWidgets('failed: what helps, and "Try again"', (tester) async {
    await page(tester, view(stage: InstallStage.failed));
    expect(
      find.text(
          'It could not be installed. Try again. If it still fails, uninstall the old version first.'),
      findsOneWidget,
    );
    expect(find.text('Try again'), findsOneWidget);
    await tap(tester, 'install');
    expect(calls, ['install']);
  });

  testWidgets('nothing changes while a question is open', (tester) async {
    await page(tester, view(busy: true));
    await tap(tester, 'install');
    await tap(tester, 'run-once');
    await tap(tester, 'desktop-shortcut');
    expect(calls, isEmpty);
  });

  testWidgets('licence and privacy are two different links', (tester) async {
    for (final stage in InstallStage.values) {
      await tester.pumpWidget(const SizedBox());
      calls.clear();
      await page(tester, view(stage: stage));
      await tap(tester, 'licence');
      await tap(tester, 'privacy');
      expect(calls, ['licence', 'privacy'], reason: '$stage');
    }
    // What the page opens for them.
    final code = File('lib/desktop/pages/install_page.dart').readAsStringSync();
    expect(code, contains('onLicence: () => openUrl(appInfo().licence)'));
    expect(code, contains('onPrivacy: () => openUrl(privacyUrl())'));
    const info = AppInfo(
      name: 'DeskInvolve',
      version: '1.1.0',
      basedOn: '1.5.5',
      website: 'https://example.com',
      source: 'https://example.com/tree/abc',
    );
    expect(info.licence, 'https://example.com/blob/abc/LICENCE');
  });

  testWidgets('by keyboard', (tester) async {
    await page(tester, view());
    for (final key in ['install', 'run-once', 'licence', 'privacy']) {
      await tabTo(tester, byKey(key));
    }
  });

  for (final hindi in [false, true]) {
    final language = hindi ? 'hi' : 'en';
    testWidgets('fits and can be reached: $language', (tester) async {
      final words = Words(hindi);
      for (final scale in [1.0, 2.0]) {
        for (final size in [const Size(800, 560), const Size(400, 500)]) {
          await tester.pumpWidget(const SizedBox());
          calls.clear();
          await page(tester, view(),
              hindi: hindi, textScale: scale, size: size);
          expect(tester.takeException(), isNull, reason: '$size x$scale');
          expect(find.text(words.installTitle), findsOneWidget);
          for (final key in ['install', 'licence', 'privacy']) {
            await tap(tester, key);
          }
          expect(calls, ['install', 'licence', 'privacy']);
        }
      }
    });

    testWidgets('pictures of the install page: $language', (tester) async {
      for (final (name, stage, options) in [
        ('1-ready', InstallStage.ready, false),
        ('2-options', InstallStage.ready, true),
        ('3-installing', InstallStage.installing, false),
        ('4-failed', InstallStage.failed, false),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await page(
          tester,
          ColoredBox(color: Look.section, child: view(stage: stage)),
          hindi: hindi,
          size: const Size(800, 640),
        );
        if (options) await tap(tester, 'options');
        await tester.pump(const Duration(milliseconds: 300));
        await shot(tester, '$language/install-$name');
      }
    });
  }
}
