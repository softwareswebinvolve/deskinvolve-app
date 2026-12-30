import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart' show globalKey;
import 'package:flutter_hbb/common/widgets/toolbar.dart' show toolbarControls;
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/deskinvolve/about.dart';
import 'package:flutter_hbb/deskinvolve/app.dart';
import 'package:flutter_hbb/deskinvolve/home.dart' show Side, openSide;
import 'package:flutter_hbb/deskinvolve/links.dart';
import 'package:flutter_hbb/deskinvolve/look.dart';
import 'package:flutter_hbb/deskinvolve/mac_permissions.dart';
import 'package:flutter_hbb/deskinvolve/quality.dart';
import 'package:flutter_hbb/deskinvolve/session_dialogs.dart';
import 'package:flutter_hbb/deskinvolve/team_screen.dart';
import 'package:flutter_hbb/deskinvolve/team_view.dart';
import 'package:flutter_hbb/deskinvolve/words.dart';
import 'package:flutter_hbb/generated_bridge.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/shortcut_model.dart';
import 'package:flutter_hbb/models/state_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';

import 'screens.dart';

class _Core extends Fake implements RustdeskImpl {
  var sessions = 0;
  final stored = <String>[];
  final local = <String, String>{};
  final display = <String, String>{};
  final builtIn = <String, String>{};

  @override
  String mainGetBuildinOption({required String key, dynamic hint}) =>
      builtIn[key] ?? '';
  @override
  bool isDisableAccount({dynamic hint}) => true;
  @override
  String sessionGetCommonSync({
    required UuidValue sessionId,
    required String key,
    required String param,
    dynamic hint,
  }) =>
      '';
  @override
  String translate({
    required String name,
    required String locale,
    dynamic hint,
  }) =>
      name;
  @override
  String mainGetUserDefaultOption({required String key, dynamic hint}) =>
      display[key] ?? '';
  @override
  Future<void> mainSetUserDefaultOption({
    required String key,
    required String value,
    dynamic hint,
  }) async =>
      display[key] = value;

  @override
  Future<String> mainGetConnectStatus({dynamic hint}) async =>
      '{"status_num": 1, "video_conn_count": $sessions}';
  @override
  String mainGetLocalOption({required String key, dynamic hint}) =>
      local[key] ?? (key == 'staff-name' ? 'Ravi Kumar' : '');
  @override
  String mainGetCommonSync({required String key, dynamic hint}) => 'true';
  @override
  Future<void> mainSetLocalOption({
    required String key,
    required String value,
    dynamic hint,
  }) async {
    local[key] = value;
    stored.add('$key=$value');
  }
}

/// A session as its toolbar sees it.
class _Toolbar extends Fake implements FFI {
  @override
  var closed = false;
  @override
  final connType = ConnType.defaultConn;
  @override
  final sessionId = UuidValue(Uuid.NAMESPACE_URL);
  @override
  late final elevationModel = ElevationModel(WeakReference(this));
  @override
  late final shortcutModel = ShortcutModel(WeakReference(this));
  @override
  final ffiModel = _Peer();
}

class _Peer extends Fake implements FfiModel {
  @override
  final pi = PeerInfo();
  @override
  final permissions = <String, bool>{};
  @override
  final viewOnly = false;
  @override
  final keyboard = false;
}

void main() {
  setUpAll(loadFonts);

  final calls = <String>[];
  Completer<void>? answer;
  setUp(() {
    calls.clear();
    answer = null;
  });
  Future<void> said(String call) async {
    calls.add(call);
    await answer?.future;
  }

  Widget home({
    bool starting = false,
    String? refusal,
    String name = 'Ravi Kumar',
    List<RecentComputer>? recent,
    Quality quality = Quality.balanced,
  }) =>
      TeamHomeView(
        recent: recent ??
            const [
              RecentComputer(
                  id: '123456789', name: 'Front desk PC', online: true),
              RecentComputer(id: '40315577', name: '', online: false),
            ],
        quality: quality,
        staffName: name,
        nameAllowed: (name) => name != 'Webinvolve',
        starting: starting,
        refusal: refusal,
        updateReady: false,
        needsPermission: false,
        onConnect: (id) => said('connect:$id'),
        onPassword: (id) => said('password:$id'),
        onFiles: (id) => said('files:$id'),
        onRemove: (computer) => calls.add('remove:${computer.id}'),
        onQuality: (q) => calls.add('quality:${q.name}'),
        onStaffName: (name) => calls.add('name:$name'),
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
    await tester.tap(find.byKey(const Key('more-123456789')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Files'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('quality-smooth')));
    expect(calls, ['connect:123456789', 'files:123456789', 'quality:smooth']);
    await show(
      tester,
      home(recent: const []),
      size: window,
      hindi: true,
    );
    await shot(tester, 'team-home-hindi');
  });

  testWidgets('what a quality is for never looks like one more choice',
      (tester) async {
    for (final hindi in [false, true]) {
      final words = Words(hindi);
      for (final size in [window, const Size(400, 500)]) {
        for (final (quality, name) in [
          (Quality.smooth, words.smooth),
          (Quality.balanced, words.balanced),
          (Quality.sharp, words.sharp),
        ]) {
          await show(tester, home(quality: quality), size: size, hindi: hindi);
          final why = find.byKey(const Key('quality-why'));
          expect(tester.widget<Text>(why).data, startsWith('$name: '));
          for (final other in Quality.values) {
            final choice = find.byKey(Key('quality-${other.name}'));
            expect(
              tester.getTopLeft(why).dy,
              greaterThanOrEqualTo(tester.getBottomLeft(choice).dy),
            );
          }
        }
      }
    }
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

  testWidgets('nobody connects without a proper name', (tester) async {
    await show(tester, home(name: ''), size: window);
    await tester.enterText(find.byKey(const Key('connect-id')), '123456789');
    await tester.tap(find.byKey(const Key('connect')));
    await tester.pump();
    expect(find.text(Words.english.nameFirst), findsOneWidget);
    await shot(tester, 'team-name-first');
    final first = find.byKey(const Key('recent-123456789'));
    await tester.tap(
      find.descendant(of: first, matching: find.text('Connect')),
    );
    await tester.tap(find.byKey(const Key('more-123456789')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Files'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('staff-name')), 'Webinvolve');
    await tester.tap(find.byKey(const Key('connect')));
    await tester.pump();
    expect(find.text(Words.english.nameNotAllowed), findsOneWidget);
    expect(calls, ['name:Webinvolve']);
    calls.clear();
    await tester.enterText(find.byKey(const Key('staff-name')), 'Asha');
    await tester.tap(find.byKey(const Key('connect')));
    expect(calls, ['name:Asha', 'connect:123456789']);
  });

  testWidgets('removing a computer is named, away from Connect, and asked', (
    tester,
  ) async {
    await show(tester, home(), size: window);
    await tester.tap(find.byKey(const Key('more-123456789')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(calls, ['remove:123456789']);
    bool? answer;
    await show(
      tester,
      RemoveView(name: 'Front desk PC', onAnswer: (yes) => answer = yes),
      padded: true,
      size: const Size(420, 220),
    );
    expect(find.text('Remove Front desk PC from this list?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    expect(answer, isFalse);
  });

  testWidgets('a link only opens a question with two ways', (tester) async {
    final answers = <String>[];
    Widget ask(String name) => AskToConnectView(
          id: '123456789',
          name: name,
          nameAllowed: (_) => true,
          onAnswer: (answer, name) => answers.add('${answer.name}:$name'),
        );
    await show(tester, ask('Ravi'), padded: true, size: const Size(420, 290));
    await shot(tester, 'team-link-question');
    expect(find.text('Connect to 123 456 789?'), findsOneWidget);
    expect(answers, isEmpty);
    await tester.tap(find.text('Ask them to accept'));
    await tester.tap(find.text('Use password'));
    await tester.tap(find.text('Cancel'));
    expect(answers, ['askThem:Ravi', 'password:Ravi', 'cancel:']);
    answers.clear();
    await tester.pumpWidget(const SizedBox());
    await show(tester, ask(''), padded: true, size: const Size(420, 370));
    await tester.tap(find.byKey(const Key('ask-them')));
    await tester.pump();
    expect(answers, isEmpty);
    expect(find.text(Words.english.nameFirst), findsOneWidget);
  });

  testWidgets('the button waits while the app starts, and a refusal is plain', (
    tester,
  ) async {
    const box = Key('connect-id');
    await show(tester, home(starting: true), size: window);
    expect(find.text('Starting…'), findsOneWidget);
    await tester.enterText(find.byKey(box), '123456789');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.tap(find.byKey(const Key('connect')), warnIfMissed: false);
    await tester.tap(
      find.byKey(const Key('password-first')),
      warnIfMissed: false,
    );
    expect(calls, isEmpty);
    await show(tester, home(refusal: 'Because.'), size: window);
    expect(find.text('Because.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('password-first')));
    expect(calls, ['password:123456789']);
  });

  testWidgets('a second press on any Connect waits for the first one', (
    tester,
  ) async {
    await show(tester, home(), size: window);
    await tester.enterText(find.byKey(const Key('connect-id')), '123456789');
    final connect = find.byKey(const Key('connect'));
    final presses = <Future<void> Function()>[
      () => tester.tap(connect),
      () => tester.testTextInput.receiveAction(TextInputAction.done),
      () => tester.tap(find.byKey(const Key('password-first'))),
      () => tester.tap(
            find.descendant(
              of: find.byKey(const Key('recent-40315577')),
              matching: find.text('Connect'),
            ),
          ),
    ];
    for (final first in presses) {
      calls.clear();
      answer = Completer();
      await tester.showKeyboard(find.byKey(const Key('connect-id')));
      await first();
      expect(calls, hasLength(1));
      // Without a new frame in between, and with one.
      for (var i = 0; i < 2; i++) {
        for (final next in presses) {
          await tester.showKeyboard(find.byKey(const Key('connect-id')));
          await next();
        }
        await tester.pump();
      }
      expect(calls, hasLength(1));
      answer!.complete();
      await tester.pump();
    }
    // Also after one that failed.
    calls.clear();
    runZonedGuarded(() {
      answer = Completer();
      tester.widget<ElevatedButton>(connect).onPressed!();
      answer!.completeError('no answer');
    }, (_, __) => calls.add('failed'));
    await tester.pump();
    answer = null;
    await tester.tap(connect);
    expect(calls, ['connect:123456789', 'failed', 'connect:123456789']);
  });

  test('only a clear "no" about the old app lets a press through', () {
    for (final hindi in [false, true]) {
      final words = Words(hindi);
      expect(oldAppProblem(words, 'no'), isNull);
      expect(oldAppProblem(words, ''), words.failed, reason: 'no answer');
      expect(
        oldAppProblem(words, 'The old DeskInvolveSupport app is running.'),
        words.oldApp(mac: Platform.isMacOS),
      );
    }
  });

  test('links are ignored while somebody can come in or is in', () {
    expect(linksWelcome(Side.choice, 0), isTrue);
    expect(linksWelcome(Side.giveHelp, 0), isTrue);
    expect(linksWelcome(Side.getHelp, 0), isFalse);
    for (final side in Side.values) {
      expect(linksWelcome(side, 1), isFalse);
    }
  });

  testWidgets('a link asks only when it may, and a session ends the question', (
    tester,
  ) async {
    final core = _Core();
    platformFFI.setBindingForTesting(core);
    addTearDown(() => openSide.value = Side.choice);
    addTearDown(() => stateGlobal.videoConnCount.value = 0);
    await tester.pumpWidget(
      MaterialApp(navigatorKey: globalKey, home: const SizedBox()),
    );
    var raised = 0;
    Future<void> link() async {
      askToConnect('123456789', toFront: () async => raised++);
      await tester.pumpAndSettle();
    }

    final question = find.byType(AskToConnectView);
    openSide.value = Side.getHelp;
    await link();
    openSide.value = Side.giveHelp;
    core.sessions = 1;
    await link();
    expect(question, findsNothing);
    expect(raised, 0, reason: 'not even the window comes up');

    core.sessions = 0;
    await link();
    expect(question, findsOneWidget);
    expect(raised, 1);
    expect(find.text('Connect to 123 456 789?'), findsOneWidget);
    expect(find.textContaining('opened by a link'), findsOneWidget);
    stateGlobal.videoConnCount.value = 1;
    await tester.pumpAndSettle();
    expect(question, findsNothing);
    expect(core.stored, isEmpty);

    // Somebody came in between the last look and the press: `connect` would fail here.
    core.sessions = 0;
    await link();
    expect(question, findsOneWidget);
    core.sessions = 1;
    await tester.tap(find.byKey(const Key('ask-them')));
    await tester.pumpAndSettle();
    expect(question, findsNothing);
  });

  test('the way to get rid of the old app is that of the system', () {
    const text = 'The old DeskInvolveSupport app is still running. Quit it.';
    for (final hindi in [false, true]) {
      final words = Words(hindi);
      final mac = words.session(text, mac: true)!;
      final windows = words.session(text, mac: false)!;
      expect(mac, allOf(contains('Quit'), contains('Stop service')));
      expect(windows, contains('Apps'));
      expect(windows, isNot(contains('Stop service')));
    }
  });

  test('a press while the app starts goes on by itself, others are told',
      () async {
    var started = 0;
    Future<String> ask(List<String> answers) => whyNotGiveHelp(
          () async => answers.length > 1 ? answers.removeAt(0) : answers.single,
          onStarting: () => started++,
          every: Duration.zero,
        );
    const starting = 'DeskInvolve is still starting. Please wait.';
    expect(await ask([starting, starting, '']), '');
    expect(started, 2);
    expect(await ask(['Please wait a few seconds']), startsWith('Please'));
    expect(started, 2);
    expect(await ask([starting]), starting, reason: 'not for ever');
  });

  /// The texts come from the core, so a change there must not leave ours behind.
  test('every refusal of the core has its own words in both languages', () {
    final source = File('../src/give_help.rs').readAsStringSync();
    final texts = [
      for (final match in RegExp(
        r'(?:pub )?const [A-Z_]+: &str =\s*"([^"]+)";',
      ).allMatches(source))
        // Not the name of a program.
        if (match[1]!.contains(' ')) match[1]!,
    ].toSet();
    expect(texts.length, greaterThanOrEqualTo(8));
    for (final hindi in [false, true]) {
      final ours = texts.map(Words(hindi).session).toSet();
      expect(ours, isNot(contains(null)));
      expect(ours.length, texts.length);
    }
  });

  testWidgets('a known name is one line, and can be changed', (tester) async {
    await show(tester, home(), size: window);
    expect(find.text('They will see your name: Ravi Kumar'), findsOneWidget);
    expect(find.byKey(const Key('staff-name')), findsNothing);
    await tester.tap(find.byKey(const Key('change-name')));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('staff-name')), 'Asha');
    expect(calls, ['name:Asha']);
  });

  testWidgets('waiting for Accept, or a password instead', (tester) async {
    Widget view({bool wrong = false, bool first = false}) => AskInView(
          wrongPassword: wrong,
          passwordFirst: first,
          onPassword: calls.add,
          onCancel: () => calls.add('cancel'),
        );
    const size = Size(420, 340);
    await show(tester, view(), padded: true, size: size);
    await shot(tester, 'team-waiting-for-accept');
    expect(find.text('Waiting for them to press Accept'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text('Use a password instead'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'k7m 2qp');
    await tester.tap(find.byKey(const Key('send-password')));
    expect(calls, ['k7m2qp']);
    expect(find.byType(Checkbox), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await show(tester, view(first: true), padded: true, size: size);
    expect(find.byType(TextField), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await show(tester, view(wrong: true), padded: true, size: size);
    expect(find.byKey(const Key('wrong-password')), findsOneWidget);
    await shot(tester, 'team-wrong-password');
  });

  test('no upstream name or jargon in our words for its messages', () {
    for (final hindi in [false, true]) {
      for (final text in [
        'ID does not exist',
        'Remote desktop is offline',
        'Closed manually by the peer',
        'Too many wrong attempts',
        'Please try 1 minute later',
        'Reset by the peer',
        'Failed to connect via rendezvous server',
        'Connection not allowed',
      ]) {
        final ours = Words(hindi).session(text);
        expect(ours, isNotNull, reason: text);
        for (final bad in ['RustDesk', 'rendezvous', 'peer', '+91']) {
          expect(ours, isNot(contains(bad)));
        }
      }
    }
    expect(Words.english.session('Connected, waiting for image...'), isNull);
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
    expect(
      argumentsComputerId(['--noinstall', '--connect', '123456789']),
      '123456789',
    );
    // The same lines as in `policy.rs`.
    for (final bad in [
      <String>[],
      ['--noinstall', 'deskinvolve://123456789'],
      ['--noinstall', '--connect', 'evil.example:21118'],
      ['--noinstall', '--connect', '123456789', '--password', 'x'],
      ['--noinstall', '--noinstall', '--connect', '123456789'],
      ['--tray', '--connect', '123456789'],
      ['--connect', '--noinstall', '123456789'],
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
        controlHasSteps: false,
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

  test('from macOS 27.3 on the Mac guide has steps', () {
    for (final (system, steps) in [
      ('Version 14.7 (Build 23H124)', false),
      ('Version 15.7.1 (Build 24G231)', false),
      ('Version 26.4 (Build 25E1)', false),
      ('Version 27.0 (Build 26A1)', false),
      ('Version 27.2.1 (Build 26B1)', false),
      ('Version 27.3 (Build 26C62)', true),
      ('Version 27.10 (Build 26F1)', true),
      ('Version 28.0 (Build 27A1)', true),
      // What a program that was built with old tools is told.
      ('Version 16.3 (Build 25D1)', false),
      ('Version 17.2 (Build 26B1)', false),
      ('Version 17.3 (Build 26C62)', true),
      ('', false),
    ]) {
      expect(MacPermission.controlHasSteps(system), steps, reason: system);
    }
  });

  testWidgets('Mac guide on 27.3: one step at a time, until it is allowed', (
    tester,
  ) async {
    final opened = <MacPermission>[];
    final allowed = {MacPermission.screen: false, MacPermission.control: false};
    for (final hindi in [false, true]) {
      final words = Words(hindi);
      for (final scale in [1.0, 2.0]) {
        Future<void> guide() => show(
              tester,
              MacPermissionsView(
                controlHasSteps: true,
                allowed: {...allowed},
                onOpen: opened.add,
                onClose: () {},
              ),
              padded: true,
              size: Size(360, scale == 1 ? 760 : 1700),
              hindi: hindi,
              textScale: scale,
            );
        opened.clear();
        allowed[MacPermission.control] = false;
        await tester.pumpWidget(const SizedBox());
        await guide();
        expect(find.text(words.macIntroSteps), findsOneWidget);
        expect(find.text('System & App Protection Override'), findsOneWidget);
        expect(find.text('Accessibility'), findsNothing);
        expect(find.byKey(const Key('mac-note')), findsOneWidget);
        await tester.tap(find.byKey(const Key('open-screen')));
        await tester.pump();
        expect(find.byType(MacOverrideStep), findsNothing);
        await tester.tap(find.byKey(const Key('open-control')));
        expect(opened, [MacPermission.screen, MacPermission.control]);
        for (var step = 1; step <= 3; step++) {
          await tester.pump();
          expect(find.byKey(Key('mac-step-$step')), findsOneWidget);
          expect(find.byType(MacOverrideStep), findsOneWidget);
          await tester.tap(find.byKey(const Key('mac-step-next')),
              warnIfMissed: false);
        }
        await tester.pump();
        expect(find.text('Allow System & App Protection Override'),
            findsOneWidget);
        await tester.tap(find.byKey(const Key('mac-step-back')));
        await tester.pump();
        expect(find.byKey(const Key('mac-step-2')), findsOneWidget);
        allowed[MacPermission.control] = true;
        await guide();
        expect(find.byType(MacOverrideStep), findsNothing);
        expect(find.byIcon(Icons.check_circle), findsOneWidget);
        expect(find.byKey(const Key('mac-note')), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    }
  });

  test('an old Smooth gets the new value once, every other choice stays',
      () async {
    const old = {
      'image_quality': 'custom',
      'custom_image_quality': '50',
      'custom-fps': '18',
    };
    final core = _Core();
    platformFFI.setBindingForTesting(core);
    core.display.addAll(old);
    await updateOldSmooth();
    expect(core.display, Quality.smooth.options);
    // Chosen by hand afterwards.
    core.display.addAll(old);
    await updateOldSmooth();
    expect(core.display, old);

    for (final other in [
      Quality.balanced.options,
      Quality.sharp.options,
      Quality.smooth.options,
      {...old, 'custom_image_quality': '60'},
      {...old, 'custom-fps': '30'},
      {...old, 'image_quality': 'low'},
    ]) {
      core.local.clear();
      core.display.addAll(other);
      await updateOldSmooth();
      expect(core.display, other);
    }
  });

  test('the app looks at the old Smooth when it starts', () {
    final main = File('lib/main.dart').readAsStringSync();
    final start = main.substring(
      main.indexOf('void runMainApp('),
      main.indexOf('runApp(App());'),
    );
    expect(start, contains('  await updateOldSmooth();\n'));
  });

  testWidgets('the menu of a session offers no camera, terminal or tunnel',
      (tester) async {
    final core = _Core();
    platformFFI.setBindingForTesting(core);
    await show(tester, const SizedBox());
    final context = tester.element(find.byType(SizedBox).first);
    List<String> menu(Map<String, String> builtIn) {
      core.builtIn
        ..clear()
        ..addAll(builtIn);
      return [
        for (final item in toolbarControls(context, '123456789', _Toolbar()))
          if (item.child is Text) (item.child as Text).data!,
      ];
    }

    const camera = 'View camera';
    const terminal = 'Terminal (beta)';
    const tunnel = 'TCP tunneling';
    expect(menu({}), containsAll(['Transfer file', camera, terminal, tunnel]));
    // The core locks both; each is enough.
    for (final (name, keys) in [
      (camera, [kOptionHideToolbarViewCamera, kOptionHideViewCameraMenu]),
      (terminal, [kOptionHideToolbarTerminal, kOptionHideTerminalMenu]),
      (tunnel, [kOptionHideToolbarTcpTunneling, kOptionHideTcpTunnelingMenu]),
    ]) {
      for (final key in keys) {
        final shown = menu({key: 'Y'});
        expect(shown, contains('Transfer file'));
        expect(shown, isNot(contains(name)), reason: key);
      }
    }
  });

  test('camera, terminal, tunnel, voice and recording are in no menu', () {
    // Next to `flutter`, also in the copy that the tests run in.
    final brand = File('../libs/hbb_common/src/brand.rs').readAsStringSync();
    for (final key in [
      kOptionHideToolbarViewCamera,
      kOptionHideToolbarTerminal,
      kOptionHideToolbarTcpTunneling,
      kOptionHideToolbarVoiceCall,
      kOptionHideViewCameraMenu,
      kOptionHideTerminalMenu,
      kOptionHideTcpTunnelingMenu,
      kOptionHideRecordingButton,
    ]) {
      expect(brand, contains('("$key", "Y")'));
    }
    // The desktop toolbar has had no voice call; it must not come back unnoticed.
    final toolbar =
        File('lib/desktop/widgets/remote_toolbar.dart').readAsStringSync();
    expect(toolbar, isNot(contains('VoiceCall')));
    final shortcuts = File('lib/models/shortcut_model.dart').readAsStringSync();
    expect(shortcuts, contains('includeVoiceCallShortcut: false'));
    expect(shortcuts, contains('!isRecordingHidden()'));
  });

  testWidgets('About: licence, origin and the exact source', (tester) async {
    final opened = <String>[];
    // As in the Mac app.
    final app = Directory.systemTemp.createTempSync('about');
    addTearDown(() => app.deleteSync(recursive: true));
    final program = File('${app.path}/Contents/MacOS/DeskInvolve');
    program.createSync(recursive: true);
    expect(AppInfo.otherLicences(program: program.path, mac: true), isNull);
    final others =
        File('${app.path}/Contents/Resources/THIRD-PARTY-LICENCES.txt')
          ..createSync(recursive: true);
    expect(AppInfo.otherLicences(program: program.path, mac: false), isNull);
    File('${program.parent.path}/THIRD-PARTY-LICENCES.txt').createSync();
    expect(
      AppInfo.otherLicences(program: program.path, mac: false),
      isNotNull,
      reason: 'Windows: beside the program',
    );
    await show(
      tester,
      AboutView(
        info: const AppInfo(
          name: 'DeskInvolve',
          version: '1.1.0',
          basedOn: '1.5.5',
          website: 'https://desk.webinvolve.com',
          source: 'https://github.com/x/y/tree/abc',
        ),
        open: opened.add,
        otherLicences: AppInfo.otherLicences(program: program.path, mac: true),
      ),
      padded: true,
      size: const Size(420, 380),
    );
    await shot(tester, 'about');
    expect(find.textContaining('AGPL-3.0'), findsOneWidget);
    expect(find.textContaining('Based on RustDesk 1.5.5'), findsOneWidget);
    expect(find.textContaining('since 29 December 2026'), findsOneWidget);
    expect(find.textContaining(Words.phone), findsOneWidget);
    expect(find.textContaining('Purslane'), findsOneWidget);
    await tester.tap(find.text(Words.english.source));
    await tester.tap(find.text(Words.english.readLicence));
    await tester.tap(find.text(Words.english.otherLicences));
    expect(opened, [
      'https://github.com/x/y/tree/abc',
      'https://github.com/x/y/blob/abc/LICENCE',
      others.uri.toString(),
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
      [Look.text, Look.purpleTint],
      [Look.text, Look.tint],
    ]) {
      expect(
        contrast(pair[0], pair[1]),
        greaterThanOrEqualTo(4.5),
        reason: '$pair',
      );
    }
  });

  test('About names a window from another source than the core', () {
    const info = AppInfo(
      name: 'DeskInvolve',
      version: '1.1.0',
      basedOn: '1.5.5',
      website: 'https://desk.webinvolve.com',
      source: 'https://github.com/x/y/tree/abc',
    );
    expect(info.mixed, '');
    expect(info.mixedWith('abc'), '');
    expect(info.mixedWith('def'), ' (window: def)');
  });
}
