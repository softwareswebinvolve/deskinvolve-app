import 'package:flutter/material.dart';
import 'package:flutter_hbb/deskinvolve/about.dart';
import 'package:flutter_hbb/deskinvolve/links.dart';
import 'package:flutter_hbb/deskinvolve/look.dart';
import 'package:flutter_hbb/deskinvolve/mac_permissions.dart';
import 'package:flutter_hbb/deskinvolve/quality.dart';
import 'package:flutter_hbb/deskinvolve/team_view.dart';
import 'package:flutter_hbb/deskinvolve/words.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screens.dart';

void main() {
  setUpAll(loadFonts);

  final calls = <String>[];
  setUp(calls.clear);

  Widget home({bool hindi = false, List<RecentComputer>? recent}) =>
      TeamHomeView(
        recent: recent ??
            const [
              RecentComputer(
                id: '123456789',
                name: 'Front desk PC',
                online: true,
              ),
              RecentComputer(id: '40315577', name: '', online: false),
            ],
        quality: Quality.balanced,
        staffName: 'Ravi Kumar',
        hindi: hindi,
        updateReady: false,
        needsPermission: false,
        onConnect: (id) => calls.add('connect:$id'),
        onFiles: (id) => calls.add('files:$id'),
        onForget: (id) => calls.add('forget:$id'),
        onQuality: (q) => calls.add('quality:${q.name}'),
        onStaffName: (name) => calls.add('name:$name'),
        onLanguage: (hindi) => calls.add('hindi:$hindi'),
        onFixPermission: () => calls.add('fix'),
        onAbout: () => calls.add('about'),
        onUpdate: () => calls.add('update'),
      );

  const window = Size(800, 600);

  testWidgets('connects to a typed number and to nothing else', (tester) async {
    await show(tester, home(), size: window);
    await shot(tester, 'team-home');
    final box = find.byKey(const Key('connect-id'));
    for (final bad in [
      '',
      '12345',
      'pc.example.com',
      '123456789@evil.example',
      '123456789/r',
    ]) {
      await tester.enterText(box, bad);
      await tester.tap(find.byKey(const Key('connect')));
      await tester.pump();
      expect(find.text(Words.english.notAnId), findsOneWidget, reason: bad);
    }
    expect(calls, isEmpty);
    await tester.enterText(box, '123 456 789');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(calls, ['connect:123456789']);
    expect(find.text(Words.english.notAnId), findsNothing);
  });

  testWidgets('recent computers and quality', (tester) async {
    await show(tester, home(), size: window);
    final first = find.byKey(const Key('recent-123456789'));
    await tester.tap(
      find.descendant(of: first, matching: find.text('Connect')),
    );
    await tester.tap(find.descendant(of: first, matching: find.text('Files')));
    await tester.tap(find.byKey(const Key('quality-smooth')));
    expect(calls, ['connect:123456789', 'files:123456789', 'quality:smooth']);
    await show(
      tester,
      home(hindi: true, recent: const []),
      size: window,
      hindi: true,
    );
    await shot(tester, 'team-home-hindi');
  });

  test('quality presets', () {
    for (final quality in Quality.values) {
      expect(
        Quality.fromImageQuality(quality.options['image_quality']!),
        quality,
      );
    }
    expect(Quality.fromImageQuality(''), Quality.balanced);
  });

  testWidgets('a link only opens a question', (tester) async {
    bool? answer;
    await show(
      tester,
      AskToConnectView(id: '123456789', onAnswer: (yes) => answer = yes),
      padded: true,
      size: const Size(420, 220),
    );
    await shot(tester, 'team-link-question');
    expect(find.text('Connect to 123 456 789?'), findsOneWidget);
    expect(answer, isNull);
    await tester.tap(find.text('Cancel'));
    expect(answer, isFalse);
  });

  test('links name one computer and carry nothing else', () {
    expect(linkComputerId('deskinvolve://123456789'), '123456789');
    expect(linkComputerId('deskinvolve://connect/123456789/'), '123456789');
    for (final bad in [
      'rustdesk://123456789',
      'deskinvolve://123456789?password=x',
      'deskinvolve://connect/123456789?relay=1',
      'deskinvolve://123456789/r@evil.example',
      'deskinvolve://file-transfer/123456789',
      'deskinvolve://config/abc',
      'deskinvolve://password/abc',
      'deskinvolve://evil.example',
      'deskinvolve://123456789\n',
      'deskinvolve://١٢٣٤٥٦٧٨٩',
      ' deskinvolve://123456789',
      '',
    ]) {
      expect(linkComputerId(bad), isNull, reason: bad);
    }
    expect(argumentsComputerId(['--connect', '123456789']), '123456789');
    expect(argumentsComputerId(['deskinvolve://123456789']), '123456789');
    for (final bad in [
      <String>[],
      ['--connect'],
      ['--play', '123456789'],
      ['--connect', '123456789', '--password', 'x'],
    ]) {
      expect(argumentsComputerId(bad), isNull, reason: '$bad');
    }
  });

  testWidgets('Mac guide: a green tick, or a button to the exact page', (
    tester,
  ) async {
    final opened = <String>[];
    await show(
      tester,
      MacPermissionsView(
        allowed: const {
          MacPermission.screen: true,
          MacPermission.control: false,
        },
        onOpen: (p) => opened.add(p.settingsUrl),
        onClose: () {},
      ),
      padded: true,
      size: const Size(420, 400),
    );
    await shot(tester, 'mac-permissions');
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(find.byKey(const Key('open-screen')), findsNothing);
    await tester.tap(find.byKey(const Key('open-control')));
    expect(opened, [
      'x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility',
    ]);
  });

  testWidgets('About: licence, origin and the exact source', (tester) async {
    final opened = <String>[];
    await show(
      tester,
      AboutView(
        info: const AppInfo(
          name: 'DeskInvolve',
          version: '1.0.0',
          basedOn: '1.5.5',
          website: 'https://desk.webinvolve.com',
          source: 'https://github.com/x/y/tree/abc',
        ),
        open: opened.add,
      ),
      padded: true,
      size: const Size(420, 380),
    );
    await shot(tester, 'about');
    expect(find.textContaining('AGPL-3.0'), findsOneWidget);
    expect(find.textContaining('Based on RustDesk 1.5.5'), findsOneWidget);
    expect(find.textContaining('Purslane'), findsOneWidget);
    await tester.tap(find.text(Words.english.source));
    await tester.tap(find.text(Words.english.readLicence));
    expect(opened, [
      'https://github.com/x/y/tree/abc',
      'https://github.com/x/y/blob/abc/LICENCE',
    ]);
  });

  test('IDs are shown in groups of three', () {
    expect(Look.grouped('123456789'), '123 456 789');
    expect(Look.grouped('1234567890'), '1 234 567 890');
  });

  test('text colours are readable', () {
    double contrast(Color a, Color b) {
      final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
      return x > y ? x / y : y / x;
    }

    for (final pair in [
      [Look.blue, Colors.white],
      [Look.blueHover, Look.tint],
      [Look.text, Look.section],
      [Look.muted, Look.section],
      [Look.amberText, Look.amberTint],
      [Look.green, Colors.white],
      [Look.red, Colors.white],
      [Look.green, Look.section],
    ]) {
      expect(
        contrast(pair[0], pair[1]),
        greaterThanOrEqualTo(4.5),
        reason: '$pair',
      );
    }
  });
}
