import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart' show isTest;
import 'package:flutter_hbb/deskinvolve/mac_permissions.dart';
import 'package:flutter_hbb/deskinvolve/app.dart' hide mayTurnOff;
import 'package:flutter_hbb/deskinvolve/app.dart' as app;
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

/// Of the part below the logo and "Back".
const supportSize = Size(400, 640);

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

  @override
  String mainGetLocalOption({required String key, dynamic hint}) => '';

  /// Answers to `mainGetCommon`, and what was done.
  final answers = <String, String>{};
  final did = <String>[];

  @override
  Future<String> mainGetCommon({required String key, dynamic hint}) async =>
      answers[key.split(':').first]!;

  @override
  Future<void> mainSetCommon({
    required String key,
    required String value,
    dynamic hint,
  }) async =>
      did.add(key);
}

class _Session extends Fake implements FFI {}

void main() {
  setUpAll(loadFonts);

  final calls = <String>[];
  Future<bool> Function() here = () async => true;
  Future<bool> Function() mayTurnOff = () async => true;
  setUp(() {
    calls.clear();
    here = () async => true;
    mayTurnOff = () async => true;
  });

  SupportHomeView home({
    String id = '123456789',
    String password = 'k7m2qp',
    Help help = Help.idle,
    Reach reach = Reach.ready,
    Map<MacPermission, bool> permissions = const {
      MacPermission.screen: false,
      MacPermission.control: false,
    },
    NoPassword noPassword = NoPassword.notYet,
    Permanent permanent = Permanent.off,
    bool updateReady = false,
  }) =>
      SupportHomeView(
        id: id,
        password: password,
        help: help,
        reach: reach,
        permissions: permissions,
        noPassword: noPassword,
        permanent: permanent,
        updateReady: updateReady,
        pressedHere: () => here(),
        onHelp: (name) => calls.add('help:$name'),
        onCancelHelp: () => calls.add('cancel'),
        onNewPassword: () => calls.add('new'),
        onCopy: (text) => calls.add('copy:$text'),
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
    expect(find.textContaining("We've got your request"), findsOneWidget);
    expect(find.textContaining(Words.phone), findsOneWidget);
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
      Help.missed: "we didn't get through. Ask again, or call ${Words.phone}",
      Help.offline: "Your request didn't reach us. Please call ${Words.phone}",
      Help.busy: 'Many people are asking',
      Help.ended: 'nobody was free in time',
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
        Reach.unreadable: "can't read its settings",
        Reach.paused: 'DeskInvolve is turned off.',
        Reach.needsPermission: 'Your Mac needs your OK for two things',
      }.entries) {
        final help = find.byKey(const Key('get-help'));
        for (final hindi in [false, true]) {
          await show(tester, home(reach: entry.key), hindi: hindi);
          if (entry.key == Reach.needsPermission) {
            expect(help, findsNothing, reason: 'one thing at a time');
          } else {
            await tester.tap(help, warnIfMissed: false);
          }
          await tester.tap(find.byKey(const Key('copy')), warnIfMissed: false);
          expect(calls, isEmpty);
        }
        await show(tester, home(reach: entry.key));
        expect(find.textContaining(entry.value), findsOneWidget);
        final usable = tester
            .widgetList<ElevatedButton>(find.byType(ElevatedButton))
            .where((button) => button.enabled);
        expect(
          usable,
          hasLength(entry.key == Reach.noServer || entry.key == Reach.unreadable
              ? 0
              : 1),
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

  testWidgets('the Mac card says what is missing now, and changes with it', (
    tester,
  ) async {
    for (final hindi in [false, true]) {
      final two = hindi ? 'दो चीज़ों' : 'two things';
      final one = hindi ? 'एक चीज़' : 'one thing';
      final see = hindi ? 'स्क्रीन देख' : 'see your screen';
      final use = hindi ? 'माउस चला' : 'use the mouse';
      Finder text(String part) => find.textContaining(part);
      for (final (screen, control) in [
        (false, false),
        (true, false),
        (false, true),
      ]) {
        final both = !screen && !control;
        await show(
          tester,
          home(
            reach: Reach.needsPermission,
            permissions: {
              MacPermission.screen: screen,
              MacPermission.control: control,
            },
          ),
          hindi: hindi,
        );
        final reason = '$hindi $screen $control';
        expect(text(two), both ? findsOneWidget : findsNothing, reason: reason);
        expect(text(one), both ? findsNothing : findsOneWidget, reason: reason);
        expect(text(see), screen ? findsNothing : findsOneWidget,
            reason: reason);
        expect(text(use), control ? findsNothing : findsOneWidget,
            reason: reason);
        await shot(
          tester,
          'support-mac-$screen-$control${hindi ? '-hi' : ''}',
        );
      }
    }
  });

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
  });

  testWidgets('says why there is no password', (tester) async {
    final copy = find.byKey(const Key('copy'));
    for (final hindi in [false, true]) {
      final words = Words(hindi);
      Future<void> without(NoPassword why) => show(
            tester,
            home(password: '', noPassword: why),
            hindi: hindi,
            size: supportSize,
          );
      await without(NoPassword.connected);
      expect(find.text(words.connected), findsOneWidget);
      expect(find.text(words.passwordLater), findsOneWidget);
      expect(find.text(words.ready), findsNothing);
      for (final (why, said) in [
        (NoPassword.notYet, null),
        (NoPassword.helping, words.endHelpFirst),
        (NoPassword.slow, words.slow),
      ]) {
        await without(why);
        expect(find.text(words.starting), findsOneWidget, reason: '$why');
        expect(find.text(words.ready), findsNothing, reason: 'nobody can come');
        final note = find.byKey(const Key('known-note'));
        expect(note, said == null ? findsNothing : findsOneWidget);
        if (said != null) expect(find.text(said), findsOneWidget);
        await tester.tap(
          find.byKey(const Key('get-help')),
          warnIfMissed: false,
        );
        await tester.tap(copy, warnIfMissed: false);
        expect(calls, isEmpty);
      }
    }
    await show(tester, home(noPassword: NoPassword.helping));
    expect(find.text('Ready'), findsOneWidget, reason: 'there is one again');
  });

  testWidgets('the old app is named instead of the ID, until it is gone',
      (tester) async {
    for (final hindi in [false, true]) {
      final words = Words(hindi);
      for (final (why, said) in [
        (NoPassword.oldApp, words.oldApp(mac: Platform.isMacOS, here: true)),
        (NoPassword.notChecked, words.cannotCheck),
      ]) {
        // Without permanent access the server is not reached meanwhile.
        for (final reach in [Reach.ready, Reach.starting, Reach.noServer]) {
          await show(
            tester,
            home(password: '', noPassword: why, reach: reach),
            hindi: hindi,
            size: supportSize,
          );
          expect(find.text(said), findsOneWidget);
          for (final key in ['id', 'password', 'copy', 'get-help', 'reach']) {
            expect(find.byKey(Key(key)), findsNothing, reason: key);
          }
          expect(find.byKey(const Key('permanent-allow')), findsOneWidget);
        }
        await show(tester, home(noPassword: why), hindi: hindi);
        expect(find.byKey(const Key('blocked')), findsNothing);
        expect(find.text('k7m2qp'), findsOneWidget);
      }
    }
  });

  testWidgets('permanent access can be turned off while somebody is connected',
      (tester) async {
    var on = true;
    Widget view(Permanent state) => PermanentAccessView(
          key: ValueKey(state),
          connected: true,
          state: state,
          needsInstall: false,
          onMac: false,
          pressedHere: () async => throw 'turning off has its own check',
          mayTurnOff: () async => true,
          makePassword: () async => throw 'no new password',
          turnOff: () async {
            on = false;
            return true;
          },
          onInstall: () {},
          onCopy: (_) {},
          onClose: () {},
        );
    await show(tester, view(Permanent.on), padded: true);
    await tester.tap(find.byKey(const Key('permanent-off')));
    await tester.pumpAndSettle();
    expect(on, isFalse);
    expect(find.byKey(const Key('permanent-busy')), findsOneWidget);
    await show(tester, view(Permanent.off), padded: true);
    expect(find.byKey(const Key('permanent-busy')), findsOneWidget);
    expect(find.byKey(const Key('permanent-off')), findsNothing);
    expect(find.byType(ElevatedButton), findsNothing);
  });

  test('the person here can always turn permanent access off', () async {
    final core = _Core();
    platformFFI.setBindingForTesting(core);
    core.answers['old-app'] = 'The old DeskInvolveSupport app is running.';
    for (final (number, answer) in [
      ('1', 'nobody'),
      ('1', '60000'),
      ('1', 'old-server'),
      ('', ''),
    ]) {
      core.answers['click-ask'] = number;
      core.answers['click-answer'] = answer;
      expect(
        await app.mayTurnOff(connected: true, say: (_) => throw 'said'),
        isTrue,
        reason: '$number $answer',
      );
    }
    // Not when a caller has just clicked. It says what helps.
    core.answers['click-ask'] = '1';
    core.answers['click-answer'] = '100';
    for (final (connected, text) in [
      (true, Words.english.disconnectFirst),
      (false, Words.english.pressAgain),
    ]) {
      final said = <String>[];
      expect(
        await app.mayTurnOff(connected: connected, say: said.add),
        isFalse,
      );
      expect(said, [text]);
    }
  });

  test('a request ends when they are in or the old app was really found',
      () async {
    final core = _Core();
    platformFFI.setBindingForTesting(core);
    const old = 'The old DeskInvolveSupport app is still running.';
    const unknown = 'DeskInvolve cannot check this computer right now.';
    for (final (sessions, answer, help, ends) in [
      (0, 'no', 'waiting', false),
      (0, old, 'waiting', true),
      (0, unknown, 'waiting', false),
      (0, '', 'waiting', false),
      (0, old, 'idle', false),
      (1, 'no', 'waiting', true),
    ]) {
      core.did.clear();
      core.answers['old-app'] = answer;
      final said = await whatIsInTheWay(
        sessions: sessions,
        password: '',
        help: help,
      );
      expect(said, answer);
      expect(core.did, ends ? ['help-request-cancel'] : isEmpty,
          reason: '$sessions $answer $help');
    }
  });

  test('a missing password has a reason only when there is one', () {
    NoPassword why(int seconds, {int sessions = 0, bool gives = false}) =>
        noPasswordReason(
          sessions: sessions,
          without: Duration(seconds: seconds),
          givesHelp: gives,
        );
    for (final gives in [false, true]) {
      for (final seconds in [0, 3, 5, 7]) {
        expect(why(seconds, gives: gives), NoPassword.notYet);
      }
      expect(why(60, sessions: 1, gives: gives), NoPassword.connected);
    }
    expect(why(8), NoPassword.notYet, reason: 'nobody gives help here');
    expect(why(8, gives: true), NoPassword.helping);
    expect(why(60, gives: true), NoPassword.helping);
    expect(why(19), NoPassword.notYet);
    expect(why(20), NoPassword.slow);
    for (final (answer, reason) in [
      ('The old DeskInvolveSupport app is still running.', NoPassword.oldApp),
      ('DeskInvolve cannot check this computer.', NoPassword.notChecked),
      ('', NoPassword.notChecked),
    ]) {
      for (final seconds in [0, 60]) {
        NoPassword beside(int sessions) => noPasswordReason(
              sessions: sessions,
              without: Duration(seconds: seconds),
              givesHelp: true,
              oldApp: answer,
            );
        expect(beside(0), reason, reason: answer);
        expect(beside(1), NoPassword.connected);
      }
    }
  });

  testWidgets('no lecture, and no warning colour when all is well', (
    tester,
  ) async {
    for (final hindi in [false, true]) {
      await show(tester, home(), hindi: hindi, size: supportSize);
      for (final word in ['OTP', 'bank', 'trust', 'unexpected', 'भरोसा']) {
        expect(find.textContaining(word), findsNothing, reason: word);
      }
      expect(find.byIcon(Icons.warning_amber_rounded), findsNothing);
    }
  });

  testWidgets('without an answer permanent access is never shown as off', (
    tester,
  ) async {
    final line = find.byKey(const Key('permanent-line'));
    final allow = find.text('Allow permanent access');
    await show(tester, home(permanent: Permanent.checking));
    expect(allow.hitTestable(), findsNothing, reason: 'not known yet');
    expect(line, findsNothing);
    expect(find.byKey(const Key('permanent')), findsNothing);
    await tester.tap(
      find.byKey(const Key('permanent-allow')),
      warnIfMissed: false,
    );
    expect(calls, isEmpty);

    await show(tester, home(permanent: Permanent.unknown));
    await shot(tester, 'support-permanent-unknown');
    expect(find.text('Cannot check permanent access now'), findsOneWidget);
    expect(allow.hitTestable(), findsNothing);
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
          mayTurnOff: () => mayTurnOff(),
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

    testWidgets('a caller cannot switch it on, install, copy or turn it off', (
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

      // Off has its own question, which lets the person here through in the end.
      here = () => throw 'asked';
      mayTurnOff = () async => false;
      await tester.pumpWidget(const SizedBox());
      await show(tester, view(state: Permanent.on), padded: true);
      final off = find.byKey(const Key('permanent-off'));
      await tester.tap(off);
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      expect(find.text(Words.english.permanentIsOn), findsOneWidget);
      expect(find.text(Words.english.permanentOffFailed), findsNothing);
      mayTurnOff = () async => true;
      await tester.tap(off);
      await tester.pumpAndSettle();
      expect(calls, ['off']);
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
            await tabTo(tester, button);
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
