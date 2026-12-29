import 'package:flutter/material.dart';
import 'package:flutter_hbb/deskinvolve/support_view.dart';
import 'package:flutter_hbb/deskinvolve/words.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screens.dart';

void main() {
  setUpAll(loadFonts);

  final calls = <String>[];
  setUp(calls.clear);

  SupportHomeView home({
    String id = '123456789',
    String password = 'k7m2qp',
    Help help = Help.idle,
    Reach reach = Reach.ready,
    bool hindi = false,
  }) =>
      SupportHomeView(
        id: id,
        password: password,
        help: help,
        reach: reach,
        hindi: hindi,
        permanentOn: false,
        updateReady: false,
        onHelp: (name) => calls.add('help:$name'),
        onCancelHelp: () => calls.add('cancel'),
        onNewPassword: () => calls.add('new'),
        onCopy: (text) => calls.add('copy:$text'),
        onLanguage: (hindi) => calls.add('hindi:$hindi'),
        onFix: () => calls.add('fix'),
        onPermanent: () => calls.add('permanent'),
        onAbout: () => calls.add('about'),
        onUpdate: () => calls.add('update'),
      );

  testWidgets('one click asks for help, and nothing is asked before it', (
    tester,
  ) async {
    await show(tester, home());
    await shot(tester, 'support-home');
    expect(calls, isEmpty);
    await tester.enterText(find.byType(TextField), ' Asha ');
    await tester.tap(find.byKey(const Key('get-help')));
    expect(calls, ['help:Asha']);
  });

  testWidgets('the ID is grouped and Copy takes ID and password together', (
    tester,
  ) async {
    await show(tester, home());
    expect(find.text('123 456 789'), findsOneWidget);
    await tester.tap(find.byKey(const Key('copy')));
    expect(calls, ['copy:Your ID: 123 456 789\nOne-time password: k7m2qp']);
    await tester.pump();
    expect(find.text('Copied'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('no help request without an ID', (tester) async {
    await show(tester, home(id: '', password: ''));
    await tester.tap(find.byKey(const Key('get-help')), warnIfMissed: false);
    await tester.tap(find.byKey(const Key('copy')), warnIfMissed: false);
    expect(calls, isEmpty);
  });

  testWidgets('waiting can be cancelled, and the ID stays visible', (
    tester,
  ) async {
    await show(tester, home(help: Help.waiting));
    await shot(tester, 'support-waiting');
    expect(find.text('Waiting for Webinvolve'), findsOneWidget);
    expect(find.text('123 456 789'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    expect(calls, ['cancel']);
  });

  testWidgets('every request state has plain words', (tester) async {
    for (final entry in {
      Help.sending: "We're letting the team know",
      Help.connecting: 'Webinvolve is about to connect',
      Help.offline: 'We could not send your request',
      Help.busy: 'Too many requests',
      Help.ended: 'Your request has ended',
    }.entries) {
      await show(tester, home(help: entry.key));
      expect(find.textContaining(entry.value), findsOneWidget);
    }
    await show(tester, home(help: Help.offline));
    await shot(tester, 'support-request-failed');
  });

  testWidgets('not ready always says why', (tester) async {
    for (final entry in {
      Reach.noServer: 'internet is working',
      Reach.paused: 'turned off',
      Reach.needsPermission: 'your Mac has to allow',
    }.entries) {
      await show(tester, home(reach: entry.key));
      expect(find.textContaining(entry.value), findsOneWidget);
    }
    await show(tester, home(reach: Reach.noServer));
    await shot(tester, 'support-not-ready');
    await show(tester, home(reach: Reach.needsPermission));
    await tester.tap(find.text('Show me how'));
    expect(calls, ['fix']);
  });

  testWidgets('the scam warning is on the first screen in both languages', (
    tester,
  ) async {
    for (final hindi in [false, true]) {
      await show(tester, home(hindi: hindi), hindi: hindi);
      final warning = tester.getRect(find.byKey(const Key('scam')));
      expect(warning.bottom, lessThan(620), reason: 'hindi: $hindi');
    }
    await shot(tester, 'support-home-hindi');
    await tester.tap(find.text('English'));
    expect(calls, ['hindi:false']);
  });

  group('permanent access', () {
    Widget view({
      bool isOn = false,
      bool needsInstall = false,
      String made = 'shown-once-example',
    }) =>
        PermanentAccessView(
          isOn: isOn,
          needsInstall: needsInstall,
          makePassword: () async {
            calls.add('make');
            return made;
          },
          turnOff: () async {
            calls.add('off');
            return true;
          },
          onInstall: () => calls.add('install'),
          onCopy: (text) => calls.add('copy:$text'),
          onClose: () => calls.add('close'),
        );

    testWidgets('makes a password only after the button, and shows it once', (
      tester,
    ) async {
      await show(tester, view(), padded: true, size: const Size(400, 420));
      await shot(tester, 'support-permanent-access');
      expect(calls, isEmpty);
      await tester.tap(find.byKey(const Key('permanent-make')));
      await tester.pumpAndSettle();
      expect(find.text('shown-once-example'), findsOneWidget);
      await shot(tester, 'support-permanent-password');
      // Opened again, it only says that access is on.
      await tester.pumpWidget(const SizedBox());
      await show(tester, view(isOn: true), padded: true);
      expect(find.byKey(const Key('permanent-password')), findsNothing);
      expect(find.byKey(const Key('permanent-make')), findsNothing);
      await tester.tap(find.byKey(const Key('permanent-off')));
      await tester.pumpAndSettle();
      expect(calls, ['make', 'off']);
      expect(find.byKey(const Key('permanent-make')), findsOneWidget);
    });

    testWidgets('says so when the password could not be stored', (
      tester,
    ) async {
      await show(tester, view(made: ''), padded: true);
      await tester.tap(find.byKey(const Key('permanent-make')));
      await tester.pumpAndSettle();
      expect(find.text(Words.english.failed), findsOneWidget);
      expect(find.byKey(const Key('permanent-password')), findsNothing);
    });

    testWidgets('needs the installed app', (tester) async {
      await show(tester, view(needsInstall: true), padded: true);
      expect(find.byKey(const Key('permanent-make')), findsNothing);
      await tester.tap(find.text('Install'));
      expect(calls, ['install']);
    });
  });
}
