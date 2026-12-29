import 'package:flutter/material.dart';
import 'package:flutter_hbb/deskinvolve/app.dart';
import 'package:flutter_hbb/deskinvolve/support_screen.dart';
import 'package:flutter_hbb/deskinvolve/support_view.dart';
import 'package:flutter_hbb/deskinvolve/words.dart';
import 'package:flutter_hbb/models/state_model.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screens.dart';

const supportSize = Size(400, 690);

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
    bool permanentOn = false,
  }) =>
      SupportHomeView(
        id: id,
        password: password,
        help: help,
        reach: reach,
        hindi: hindi,
        permanentOn: permanentOn,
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
    await show(tester, home(), size: supportSize);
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
    expect(find.textContaining('+91 78894 02820'), findsOneWidget);
    expect(find.text('123 456 789'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    expect(calls, ['cancel']);
  });

  testWidgets('every request state has plain words and a way on', (
    tester,
  ) async {
    for (final entry in {
      Help.sending: 'Telling Webinvolve',
      Help.connecting: 'Webinvolve is about to connect',
      Help.missed: 'Not connected yet. Call +91 78894 02820',
      Help.offline: 'We could not send your request. Call +91 78894 02820',
      Help.busy: 'Too many requests',
      Help.ended: 'Nobody could take your request',
    }.entries) {
      await show(tester, home(help: entry.key));
      expect(find.textContaining(entry.value), findsOneWidget);
    }
    await show(tester, home(help: Help.missed));
    await shot(tester, 'support-request-missed');
    await tester.tap(find.text('Ask again'));
    expect(calls, ['help:']);
  });

  testWidgets(
    'not ready: one reason stands out and nothing else looks usable',
    (tester) async {
      for (final entry in {
        Reach.noServer: 'Check your internet',
        Reach.unreadable: 'cannot read its settings',
        Reach.paused: 'turned off',
        Reach.needsPermission: 'allow two things on your Mac',
      }.entries) {
        for (final hindi in [false, true]) {
          await show(tester, home(reach: entry.key), hindi: hindi);
          await tester.tap(
            find.byKey(const Key('get-help')),
            warnIfMissed: false,
          );
          await tester.tap(find.byKey(const Key('copy')), warnIfMissed: false);
          expect(calls, isEmpty);
          expect(find.byKey(const Key('help-note')), findsOneWidget);
          expect(find.byKey(const Key('known-note')), findsOneWidget);
        }
        await show(tester, home(reach: entry.key));
        expect(find.textContaining(entry.value), findsOneWidget);
        expect(
          find.byType(ElevatedButton),
          entry.key == Reach.noServer || entry.key == Reach.unreadable
              ? findsNothing
              : findsOneWidget,
        );
      }
      await show(tester, home(reach: Reach.noServer));
      await shot(tester, 'support-no-internet');
      await show(tester, home(reach: Reach.needsPermission));
      await shot(tester, 'support-mac-first');
      await tester.tap(find.byKey(const Key('allow')));
      expect(calls, ['fix']);
    },
  );

  testWidgets('an invented ID and password are never shown', (tester) async {
    await show(tester, home(reach: Reach.unreadable));
    expect(find.text('123 456 789'), findsNothing);
    expect(find.text('k7m2qp'), findsNothing);
    expect(find.textContaining('internet'), findsNothing);
    await shot(tester, 'support-unreadable');
    await show(tester, home(reach: Reach.unreadable), hindi: true);
    await shot(tester, 'support-unreadable-hi');
  });

  test('unreadable settings come before every other reason', () {
    expect(
      supportReach(
        paused: true,
        permissions: [false],
        service: serviceStatus(-2),
      ),
      Reach.unreadable,
    );
    expect(serviceStatus(-1), SvcStatus.notReady);
    expect(serviceStatus(0), SvcStatus.connecting);
    expect(serviceStatus(1), SvcStatus.ready);
  });

  testWidgets('the first way never mentions Webinvolve', (tester) async {
    await show(tester, home());
    expect(
      find.textContaining('Webinvolve'),
      findsOneWidget,
      reason: 'only the button of the second way',
    );
    expect(
      find.text('Share these only with someone you trust.'),
      findsOneWidget,
    );
  });

  testWidgets('everything fits without scrolling in both languages', (
    tester,
  ) async {
    for (final hindi in [false, true]) {
      await show(
        tester,
        home(hindi: hindi),
        hindi: hindi,
        size: supportSize,
      );
      expect(
        tester.getRect(find.byKey(const Key('scam'))).bottom,
        lessThan(supportSize.height - 40),
        reason: 'hindi: $hindi',
      );
    }
    await shot(tester, 'support-home-hindi');
    await tester.tap(find.text('English'));
    expect(calls, ['hindi:false']);
  });

  testWidgets('with permanent access the warning does not promise safety', (
    tester,
  ) async {
    await show(tester, home(permanentOn: true));
    expect(find.text('Permanent access is on'), findsOneWidget);
    expect(
      find.textContaining('nobody can connect while it is closed'),
      findsNothing,
    );
    expect(find.textContaining('does not keep people out'), findsOneWidget);
  });

  group('permanent access', () {
    Widget view({
      bool isOn = false,
      bool needsInstall = false,
      bool onMac = false,
      String made = 'shown-once-example',
    }) =>
        PermanentAccessView(
          isOn: isOn,
          needsInstall: needsInstall,
          onMac: onMac,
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
      await tester.tap(find.text('Copy password'));
      await tester.pump();
      expect(calls, ['make', 'copy:shown-once-example']);
      expect(find.text('Copied'), findsOneWidget);
      calls.remove('copy:shown-once-example');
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
      await show(tester, view(needsInstall: true, onMac: true), padded: true);
      expect(find.text('Install'), findsNothing);
      expect(find.textContaining('onto Applications'), findsOneWidget);
    });
  });
}
