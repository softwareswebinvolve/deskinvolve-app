import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart' show isTest;
import 'package:flutter_hbb/deskinvolve/app.dart';
import 'package:flutter_hbb/deskinvolve/support_screen.dart';
import 'package:flutter_hbb/deskinvolve/support_view.dart';
import 'package:flutter_hbb/deskinvolve/words.dart';
import 'package:flutter_hbb/generated_bridge.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/server_model.dart';
import 'package:flutter_hbb/models/state_model.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screens.dart';

const supportSize = Size(400, 690);

/// The core, which gives no password while it hides it.
class _Core extends Fake implements RustdeskImpl {
  var password = '';

  @override
  String translate({
    required String name,
    required String locale,
    dynamic hint,
  }) =>
      name;

  @override
  Future<String> mainGetTemporaryPassword({dynamic hint}) async => password;

  @override
  Future<String> mainGetOption({required String key, dynamic hint}) async => '';
}

class _Session extends Fake implements FFI {}

void main() {
  setUpAll(loadFonts);

  final calls = <String>[];
  Future<bool> Function() here = () async => true;
  setUp(() {
    calls.clear();
    here = () async => true;
  });

  SupportHomeView home({
    String id = '123456789',
    String password = 'k7m2qp',
    Help help = Help.idle,
    Reach reach = Reach.ready,
    bool hindi = false,
    Permanent permanent = Permanent.off,
    bool updateReady = false,
  }) =>
      SupportHomeView(
        id: id,
        password: password,
        help: help,
        reach: reach,
        hindi: hindi,
        permanent: permanent,
        updateReady: updateReady,
        pressedHere: () => here(),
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

  testWidgets('a used-up password is not shown until there is a new one', (
    tester,
  ) async {
    isTest = true; // no timers in the model
    addTearDown(() => isTest = false);
    final core = _Core();
    platformFFI.setBindingForTesting(core);
    final session = _Session();
    final model = ServerModel(WeakReference(session));
    var told = 0;
    model.addListener(() => told++);
    Future<void> read(String password) async {
      core.password = password;
      await model.updatePasswordModel();
      await show(tester, home(password: model.serverPasswd.text));
    }

    await read('k7m2qp');
    expect(find.text('k7m2qp'), findsOneWidget);
    told = 0;
    // During a session and for a while after it.
    await read('');
    expect(told, 1, reason: 'the screen is drawn again');
    expect(find.text('k7m2qp'), findsNothing);
    await tester.tap(find.byKey(const Key('copy')), warnIfMissed: false);
    expect(calls, isEmpty);
    await read('w3x9ab');
    expect(find.text('w3x9ab'), findsOneWidget);
    await tester.tap(find.byKey(const Key('copy')));
    expect(calls, ['copy:Your ID: 123 456 789\nOne-time password: w3x9ab']);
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
    await show(tester, home(permanent: Permanent.on));
    expect(find.text('Permanent access is on'), findsOneWidget);
    expect(
      find.textContaining('nobody can connect while it is closed'),
      findsNothing,
    );
    expect(find.textContaining('does not keep people out'), findsOneWidget);
  });

  testWidgets('without an answer permanent access is never shown as off', (
    tester,
  ) async {
    for (final state in [Permanent.checking, Permanent.unknown]) {
      await show(tester, home(permanent: state));
      expect(find.textContaining('nobody can connect'), findsNothing);
      expect(find.textContaining('may not keep people out'), findsOneWidget);
    }
    await shot(tester, 'support-permanent-unknown');
    expect(find.text('Cannot check permanent access now'), findsOneWidget);
    expect(find.text('Allow permanent access'), findsNothing);
    await tester.tap(find.byKey(const Key('permanent')));
    expect(calls, ['permanent']);

    const soon = Duration(seconds: 1), later = Duration(seconds: 5);
    expect(permanentAfter('unknown', soon), Permanent.checking);
    expect(permanentAfter('unknown', later), Permanent.unknown);
    expect(permanentAfter('', later), Permanent.unknown);
    expect(permanentAfter('off', soon), Permanent.off);
    expect(permanentAfter('on', later), Permanent.on);
  });

  group('permanent access', () {
    Widget view({
      Permanent state = Permanent.off,
      bool needsInstall = false,
      bool onMac = false,
      String made = 'shown-once-example',
      bool turnsOff = true,
    }) =>
        PermanentAccessView(
          state: state,
          needsInstall: needsInstall,
          onMac: onMac,
          pressedHere: () => here(),
          makePassword: () async {
            calls.add('make');
            return made;
          },
          turnOff: () async {
            calls.add('off');
            return turnsOff;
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
      await show(tester, view(state: Permanent.on), padded: true);
      expect(find.byKey(const Key('permanent-password')), findsNothing);
      expect(find.byKey(const Key('permanent-make')), findsNothing);
      await tester.tap(find.byKey(const Key('permanent-off')));
      await tester.pumpAndSettle();
      expect(calls, ['make', 'off']);
      expect(find.byKey(const Key('permanent-make')), findsOneWidget);
    });

    testWidgets('can be turned off when nobody knows whether it is on', (
      tester,
    ) async {
      await show(
        tester,
        view(state: Permanent.unknown, needsInstall: true),
        padded: true,
      );
      expect(find.text('Cannot check permanent access now'), findsOneWidget);
      expect(find.byKey(const Key('permanent-make')), findsNothing);
      await tester.tap(find.byKey(const Key('permanent-off')));
      await tester.pumpAndSettle();
      expect(calls, ['off']);
      expect(find.text('Cannot check permanent access now'), findsNothing);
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

    testWidgets('says that it may still be on when it was not turned off', (
      tester,
    ) async {
      for (final state in [Permanent.unknown, Permanent.on]) {
        await tester.pumpWidget(const SizedBox());
        await show(tester, view(state: state, turnsOff: false), padded: true);
        await tester.tap(find.byKey(const Key('permanent-off')));
        await tester.pumpAndSettle();
        expect(find.text(Words.english.permanentOffFailed), findsOneWidget);
        expect(find.byKey(const Key('permanent-off')), findsOneWidget);
        expect(find.byKey(const Key('permanent-make')), findsNothing);
      }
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

    testWidgets('a caller cannot switch it on, install or copy, only off', (
      tester,
    ) async {
      var answer = Completer<bool>();
      here = () => answer.future;
      await show(tester, view(), padded: true);
      final make = find.byKey(const Key('permanent-make'));
      await tester.tap(make);
      await tester.pump(const Duration(milliseconds: 300));
      expect(calls, isEmpty);
      answer.complete(false);
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      expect(find.text(Words.english.failed), findsNothing);

      // The person presses again.
      here = () async => true;
      await tester.tap(make);
      await tester.pumpAndSettle();
      expect(calls, ['make']);
      here = () async => false;
      await tester.tap(find.byKey(const Key('permanent-copy')));
      await tester.pumpAndSettle();
      expect(calls, ['make']);
      expect(find.text('Copied'), findsNothing);

      calls.clear();
      await tester.pumpWidget(const SizedBox());
      await show(tester, view(needsInstall: true), padded: true);
      await tester.tap(find.byKey(const Key('install')));
      await tester.pumpAndSettle();
      expect(calls, isEmpty);

      // Off never asks, so nothing can hold it up.
      here = () => throw 'asked';
      await tester.pumpWidget(const SizedBox());
      await show(tester, view(state: Permanent.on), padded: true);
      await tester.tap(find.byKey(const Key('permanent-off')));
      expect(calls, ['off']);
      await tester.pumpAndSettle();
      await tester.tap(find.text(Words.english.close));
      expect(calls, ['off', 'close']);
    });
  });

  testWidgets('sensitive buttons wait for the answer, by click and by key', (
    tester,
  ) async {
    final buttons = {
      'get-help': (home(), 'help:'),
      'new-password': (home(), 'new'),
      'copy': (home(), 'copy:'),
      'turn-on': (home(reach: Reach.paused), 'fix'),
      'allow': (home(reach: Reach.needsPermission), 'fix'),
      'update': (home(updateReady: true), 'update'),
    };
    for (final entry in buttons.entries) {
      final (screen, action) = entry.value;
      for (final byKey in [false, true]) {
        calls.clear();
        await tester.pumpWidget(const SizedBox());
        await show(tester, screen, size: supportSize);
        final button = find.byKey(Key(entry.key));
        Future<void> press() async {
          if (byKey) {
            // As a person does it: Tab until the button has the focus, then Enter.
            bool reached() {
              var found = false;
              final element = tester.element(button);
              FocusManager.instance.primaryFocus?.context
                  ?.visitAncestorElements((parent) {
                found = parent == element;
                return !found;
              });
              return found;
            }

            for (var i = 0; i < 30 && !reached(); i++) {
              await tester.sendKeyEvent(LogicalKeyboardKey.tab);
              await tester.pump();
            }
            expect(reached(), isTrue, reason: entry.key);
            await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          } else {
            await tester.tap(button);
          }
          await tester.pump();
        }

        // Late, and then it was a caller.
        final late = Completer<bool>();
        var asked = 0;
        here = () {
          asked++;
          return late.future;
        };
        await press();
        await tester.pump(const Duration(seconds: 1));
        expect(asked, 1, reason: '${entry.key} $byKey');
        expect(calls, isEmpty);
        // Pressing on meanwhile asks nothing more and does nothing.
        await press();
        expect(asked, 1);
        late.complete(false);
        await tester.pump();
        expect(calls, isEmpty);

        here = () async => true;
        await press();
        await tester.pump();
        expect(calls, hasLength(1));
        expect(calls.single, startsWith(action));
        await tester.pump(const Duration(seconds: 3));
      }
    }
  });

  testWidgets('cancelling a help request never asks', (tester) async {
    here = () => throw 'asked';
    await show(tester, home(help: Help.waiting));
    await tester.tap(find.text(Words.english.cancel));
    expect(calls, ['cancel']);
  });
}
