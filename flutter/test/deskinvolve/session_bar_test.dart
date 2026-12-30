import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common/shared_state.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/desktop/widgets/remote_toolbar.dart'
    show ToolbarState;
import 'package:flutter_hbb/desktop/widgets/tabbar_widget.dart';
import 'package:flutter_hbb/deskinvolve/picture.dart';
import 'package:flutter_hbb/deskinvolve/session_bar_screen.dart';
import 'package:flutter_hbb/deskinvolve/session_bar_view.dart';
import 'package:flutter_hbb/deskinvolve/words.dart';
import 'package:flutter_hbb/generated_bridge.dart' show RustdeskImpl;
import 'package:flutter_hbb/models/chat_model.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/shortcut_model.dart';
import 'package:flutter_hbb/models/state_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';

import 'screens.dart';

const _id = '123456789';

class _Core extends Fake implements RustdeskImpl {
  final calls = <String>[];
  final builtIn = <String, String>{};
  final toggles = <String>{};
  var alias = '';
  var quality = 'balanced';
  var view = 'adaptive';

  @override
  String mainGetBuildinOption({required String key, dynamic hint}) =>
      builtIn[key] ?? '';
  @override
  bool isDisableAccount({dynamic hint}) => true;
  @override
  bool isIncomingOnly({dynamic hint}) => false;
  @override
  bool isOutgoingOnly({dynamic hint}) => false;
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
  String getLocalFlutterOption({required String k, dynamic hint}) => '';
  @override
  String mainGetLocalOption({required String key, dynamic hint}) => '';
  @override
  String mainGetPeerOptionSync({
    required String id,
    required String key,
    dynamic hint,
  }) =>
      key == 'alias' ? alias : '';
  @override
  Future<bool?> sessionGetToggleOption({
    required UuidValue sessionId,
    required String arg,
    dynamic hint,
  }) async =>
      toggles.contains(arg);
  @override
  Future<String?> sessionGetViewStyle({
    required UuidValue sessionId,
    dynamic hint,
  }) async =>
      view;
  @override
  Future<String?> sessionGetImageQuality({
    required UuidValue sessionId,
    dynamic hint,
  }) async =>
      quality;
  @override
  Future<void> sessionSetViewStyle({
    required UuidValue sessionId,
    required String value,
    dynamic hint,
  }) async =>
      calls.add('view $value');
  @override
  Future<void> sessionSetImageQuality({
    required UuidValue sessionId,
    required String value,
    dynamic hint,
  }) async =>
      calls.add('quality $value');
  @override
  Future<void> sessionSetCustomImageQuality({
    required UuidValue sessionId,
    required int value,
    dynamic hint,
  }) async =>
      calls.add('custom $value');
  @override
  Future<void> sessionSetCustomFps({
    required UuidValue sessionId,
    required int fps,
    dynamic hint,
  }) async =>
      calls.add('fps $fps');
  @override
  Future<void> sessionRestartRemoteDevice({
    required UuidValue sessionId,
    dynamic hint,
  }) async =>
      calls.add('restart');
  @override
  Future<void> sessionCtrlAltDel({
    required UuidValue sessionId,
    dynamic hint,
  }) async =>
      calls.add('ctrl-alt-del');
  @override
  Future<void> sessionRefresh({
    required UuidValue sessionId,
    required int display,
    dynamic hint,
  }) async =>
      calls.add('refresh $display');
  @override
  String? sessionGetDisplaysAsIndividualWindows({
    required UuidValue sessionId,
    dynamic hint,
  }) =>
      'N';
  @override
  Future<void> sessionSwitchDisplay({
    required bool isDesktop,
    required UuidValue sessionId,
    required Int32List value,
    dynamic hint,
  }) async =>
      calls.add('display $value');
}

class _Model extends Fake with ChangeNotifier implements FfiModel {
  @override
  final pi = PeerInfo();
  @override
  final permissions = <String, bool>{};
  @override
  var viewOnly = false;
  @override
  bool get keyboard => permissions['keyboard'] != false;
  @override
  late final picture = PictureGuard(() {});
  @override
  int? lastUserDisplay;
  @override
  int? pendingMonitorRestore;
  @override
  void cancelPendingRestoreTimer() {}
  @override
  switchToNewDisplay(int display, UuidValue sessionId, String peerId,
      {bool updateCursorPos = false}) {
    pi.currentDisplay = display;
    CurrentDisplayState.find(peerId).value = display;
  }

  void changed() => notifyListeners();
}

class _Canvas extends Fake implements CanvasModel {
  @override
  updateViewStyle({refreshMousePos = true, notify = true}) async {}
}

class _Chat extends Fake implements ChatModel {
  final calls = <String>[];
  @override
  changeCurrentKey(MessageKey key) => calls.add('key ${key.peerId}');
  @override
  toggleChatOverlay({Offset? chatInitPos, bool requestSoftKeyboard = true}) =>
      calls.add('toggle');
}

class _Session extends Fake implements FFI {
  @override
  var closed = false;
  @override
  var id = _id;
  @override
  final connType = ConnType.defaultConn;
  @override
  final sessionId = UuidValue(Uuid.NAMESPACE_URL);
  @override
  late final elevationModel = ElevationModel(WeakReference(this));
  @override
  late final shortcutModel = ShortcutModel(WeakReference(this));
  @override
  late final qualityMonitorModel = QualityMonitorModel(WeakReference(this));
  @override
  final _Model ffiModel = _Model();
  @override
  final _Canvas canvasModel = _Canvas();
  @override
  final _Chat chatModel = _Chat();

  void peer({
    String platform = kPeerPlatformWindows,
    int screens = 1,
    bool sas = true,
    bool multiWindows = true,
  }) {
    final pi = ffiModel.pi;
    pi.platform = platform;
    pi.version = '1.4.9';
    pi.hostname = 'Asha-PC';
    pi.sasEnabled = sas;
    pi.isSupportMultiUiSession = multiWindows;
    pi.displays.value = [for (var i = 0; i < screens; i++) Display()];
    pi.displaysCount.value = screens;
    pi.isSet.value = true;
    elevationModel.onPeerInfo(pi);
  }
}

/// The bar with every button, without a session behind it.
class _Bar extends StatelessWidget {
  const _Bar(this.calls, this.memory, {this.name = 'Asha'});

  final List<String> calls;
  final SessionBarMemory memory;
  final String name;

  @override
  Widget build(BuildContext context) {
    final words = Words.of(context);
    BarChoice choice(String key, String label, {bool chosen = false}) =>
        BarChoice(
          key: key,
          label: label,
          selected: chosen,
          onTap: () => calls.add(key),
        );
    return SessionBarView(
      name: name,
      status: ValueNotifier(
          const PeerStatus(PeerState.good, 'Delay: 34 ms\nCodec: H265')),
      memory: memory,
      screens: [choice('screen-0', '1'), choice('screen-1', '2')],
      onFiles: () => calls.add('files'),
      onChat: (_) => calls.add('chat'),
      picture: () async => [
        [
          choice('quality-smooth', words.smooth),
          choice('quality-balanced', words.balanced, chosen: true),
          choice('quality-sharp', words.sharp),
        ],
        [
          choice('view-adaptive', words.fit, chosen: true),
          choice('view-original', words.actualSize),
        ],
      ],
      more: () => [
        choice('fullscreen', words.fullScreen),
        choice('ctrl-alt-del', words.ctrlAltDel),
        choice('elevate', words.askAdmin),
        choice('paste', words.pasteTyping),
        choice('refresh', words.refresh),
        BarChoice(
          key: 'restart',
          label: words.restartTheirs,
          question: words.restartAsk,
          yes: words.restart,
          onTap: () => calls.add('restart'),
        ),
      ],
      onEnd: () => calls.add('end'),
    );
  }
}

Finder _byKey(String key) => find.byKey(Key(key));

const _buttons = ['screens', 'files', 'chat', 'picture', 'more', 'end'];

void main() {
  setUpAll(loadFonts);

  final calls = <String>[];
  late SessionBarMemory memory;
  setUp(() {
    calls.clear();
    memory = SessionBarMemory();
  });

  // The minute's timer must be gone when a test ends.
  void barTest(String name, Future<void> Function(WidgetTester) body) =>
      testWidgets(name, (tester) async {
        await body(tester);
        await tester.pumpWidget(const SizedBox());
        memory.dispose();
      });

  Future<void> bar(
    WidgetTester tester, {
    double width = 1280,
    bool hindi = false,
    double textScale = 1,
    String name = 'Asha',
  }) =>
      show(
        tester,
        _Bar(calls, memory, name: name),
        size: Size(width, 700),
        hindi: hindi,
        textScale: textScale,
      );

  for (final hindi in [false, true]) {
    final language = hindi ? 'Hindi' : 'English';
    final words = Words(hindi);

    barTest('$language: End and every button at 1280, 800 and 400',
        (tester) async {
      for (final width in [1280.0, 800.0, 400.0]) {
        for (final scale in [1.0, 2.0]) {
          final reason = '$width x$scale';
          await tester.pumpWidget(const SizedBox());
          await bar(
            tester,
            width: width,
            hindi: hindi,
            textScale: scale,
            name: 'Reception desk computer upstairs',
          );
          expect(tester.takeException(), isNull, reason: reason);
          for (final name in _buttons) {
            final button = _byKey('bar-$name');
            expect(button.hitTestable(), findsOneWidget,
                reason: '$reason $name');
            final where = tester.getRect(button);
            expect(where.left, greaterThanOrEqualTo(0), reason: reason);
            expect(where.right, lessThanOrEqualTo(width), reason: reason);
          }
          // End is last, and keeps its word.
          expect(
            tester.getRect(_byKey('bar-end')).left,
            greaterThanOrEqualTo(tester.getRect(_byKey('bar-more')).right),
          );
          expect(find.text(words.end), findsOneWidget, reason: reason);
          // Words go before buttons do.
          final worded = width == 1280 || (width == 800 && scale == 1);
          if (worded || width == 400) {
            for (final word in [
              words.screens,
              words.files,
              words.chat,
              words.picture,
              words.more,
            ]) {
              expect(find.text(word), worded ? findsOneWidget : findsNothing,
                  reason: '$reason $word');
            }
          }
        }
      }
    });

    barTest('$language: the tab keeps the name and End at every width',
        (tester) async {
      for (final width in [1280.0, 800.0, 400.0]) {
        await tester.pumpWidget(const SizedBox());
        memory.dispose();
        memory = SessionBarMemory();
        await bar(tester, width: width, hindi: hindi);
        await tester.pump(SessionBarMemory.openFor);
        expect(_byKey('session-tab'), findsOneWidget);
        expect(find.text('Asha'), findsOneWidget);
        expect(_byKey('bar-end').hitTestable(), findsOneWidget);
        expect(_byKey('bar-files'), findsNothing);
        await tester.tap(_byKey('bar-end'));
        expect(calls, ['end']);
        calls.clear();
      }
    });
  }

  barTest('open for the first minute, then a tab, and open again',
      (tester) async {
    await bar(tester);
    await tester.pump(const Duration(seconds: 59));
    expect(_byKey('session-bar'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(_byKey('session-tab'), findsOneWidget);
    // Full screen, on another display, much later: still one press away.
    tester.view.physicalSize = const Size(2560, 1440) * 2;
    await tester.pump(const Duration(minutes: 30));
    for (var time = 0; time < 3; time++) {
      await tester.tap(_byKey('open-bar'));
      await tester.pump();
      expect(_byKey('session-bar'), findsOneWidget);
      final where = tester.getRect(_byKey('session-bar'));
      expect((where.center.dx - 1280).abs(), lessThan(1));
      // The pointer goes back to the picture.
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: where.center);
      await mouse.moveTo(const Offset(30, 600));
      await tester.pump(const Duration(seconds: 61));
      expect(_byKey('session-tab'), findsOneWidget);
      await mouse.removePointer();
    }
  });

  barTest('it does not shrink under the pointer or an open list',
      (tester) async {
    await bar(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: const Offset(30, 600));
    await mouse.moveTo(tester.getCenter(_byKey('session-bar')));
    await tester.pump(const Duration(minutes: 2));
    expect(_byKey('session-bar'), findsOneWidget);
    await mouse.moveTo(const Offset(30, 600));
    await tester.pump();
    expect(_byKey('session-tab'), findsOneWidget);

    memory.open();
    await tester.pump();
    await tester.tap(_byKey('bar-more'));
    await tester.pump();
    await tester.pump(const Duration(minutes: 2));
    expect(_byKey('session-panel'), findsOneWidget);
    await tester.tapAt(const Offset(30, 600));
    await tester.pump();
    expect(_byKey('session-panel'), findsNothing);
    expect(_byKey('session-tab'), findsOneWidget);
  });

  barTest('pointing or tabbing at the tab does not open it by itself',
      (tester) async {
    await bar(tester);
    await tester.pump(SessionBarMemory.openFor);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: const Offset(30, 600));
    await mouse.moveTo(tester.getCenter(_byKey('open-bar')));
    await tester.pump();
    expect(_byKey('session-tab'), findsOneWidget);
    await tabTo(tester, _byKey('open-bar'));
    expect(_byKey('session-tab'), findsOneWidget);
  });

  barTest('a page built anew does not open the bar again', (tester) async {
    await bar(tester);
    await tester.pump(SessionBarMemory.openFor);
    await tester.pumpWidget(const SizedBox());
    await bar(tester);
    expect(_byKey('session-tab'), findsOneWidget);
  });

  barTest('delay and codec only on hover', (tester) async {
    await bar(tester);
    expect(find.text('Good'), findsOneWidget);
    expect(find.textContaining('34 ms'), findsNothing);
    expect(find.textContaining('H265'), findsNothing);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(_byKey('peer-name')));
    await tester.pump(const Duration(seconds: 2));
    expect(find.textContaining('34 ms'), findsOneWidget);
    expect(find.textContaining('H265'), findsOneWidget);
  });

  barTest('every button has a tooltip', (tester) async {
    for (final width in [1280.0, 400.0]) {
      await tester.pumpWidget(const SizedBox());
      await bar(tester, width: width);
      for (final name in _buttons) {
        expect(
          find.ancestor(
              of: _byKey('bar-$name'), matching: find.byType(Tooltip)),
          findsOneWidget,
          reason: name,
        );
      }
    }
    await tester.pump(SessionBarMemory.openFor);
    for (final key in ['open-bar', 'bar-end']) {
      expect(
        find.ancestor(of: _byKey(key), matching: find.byType(Tooltip)),
        findsOneWidget,
        reason: key,
      );
    }
  });

  barTest('everything by keyboard', (tester) async {
    await bar(tester);
    Future<void> press(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pump();
      await tester.pump();
    }

    for (final name in ['files', 'chat', 'end']) {
      await tabTo(tester, _byKey('bar-$name'));
      await press(LogicalKeyboardKey.enter);
    }
    expect(calls, ['files', 'chat', 'end']);
    calls.clear();

    await tabTo(tester, _byKey('bar-picture'));
    await press(LogicalKeyboardKey.enter);
    // The focus is on the first choice.
    await press(LogicalKeyboardKey.space);
    expect(calls, ['quality-smooth']);
    calls.clear();
    expect(_byKey('session-panel'), findsNothing);

    // Back on the button that opened it.
    await press(LogicalKeyboardKey.enter);
    expect(_byKey('session-panel'), findsOneWidget);
    await press(LogicalKeyboardKey.escape);
    expect(_byKey('session-panel'), findsNothing);
    await press(LogicalKeyboardKey.enter);
    expect(_byKey('session-panel'), findsOneWidget);
    await press(LogicalKeyboardKey.escape);

    await tabTo(tester, _byKey('bar-screens'));
    await press(LogicalKeyboardKey.enter);
    await press(LogicalKeyboardKey.enter);
    expect(calls, ['screen-0']);
  });

  barTest('the tab opens by keyboard, and the focus goes into the bar',
      (tester) async {
    await bar(tester);
    await tester.pump(SessionBarMemory.openFor);
    await tabTo(tester, _byKey('open-bar'));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump();
    expect(_byKey('session-bar'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump();
    // The first button is Screens.
    expect(_byKey('screen-0'), findsOneWidget);
  });

  barTest('Restart asks once', (tester) async {
    await bar(tester);
    Future<void> tap(String key) async {
      await tester.tap(_byKey(key));
      await tester.pump();
    }

    await tap('bar-more');
    await tap('restart');
    expect(find.text('Restart their computer now?'), findsOneWidget);
    expect(calls, isEmpty);
    await tap('ask-no');
    expect(calls, isEmpty);
    expect(_byKey('session-panel'), findsNothing);
    // Asked again the next time, and then done at once.
    await tap('bar-more');
    await tap('restart');
    await tap('ask-yes');
    expect(calls, ['restart']);
    expect(_byKey('session-panel'), findsNothing);
    expect(find.byType(Dialog), findsNothing);
  });

  // Pictures, when DESKINVOLVE_SHOTS names a folder.
  for (final hindi in [false, true]) {
    final language = hindi ? 'hi' : 'en';
    barTest('pictures of the bar: $language', (tester) async {
      Future<void> picture(
        String name, {
        double width = 1000,
        double height = 420,
        List<String> taps = const [],
        bool shrunk = false,
      }) async {
        await tester.pumpWidget(const SizedBox());
        memory.dispose();
        memory = SessionBarMemory();
        await show(
          tester,
          ColoredBox(
            // In place of the other computer's picture.
            color: const Color(0xFF5B7089),
            child: SizedBox.expand(
              child: _Bar(calls, memory, name: 'Asha'),
            ),
          ),
          size: Size(width, height),
          hindi: hindi,
        );
        if (shrunk) await tester.pump(SessionBarMemory.openFor);
        for (final key in taps) {
          await tester.tap(_byKey(key));
          await tester.pump(const Duration(milliseconds: 300));
        }
        await tester.pump(const Duration(seconds: 1));
        await shot(tester, '$language/$name');
      }

      await picture('1-bar', height: 120);
      await picture('2-bar-800', width: 800, height: 120);
      await picture('3-bar-400', width: 400, height: 120);
      await picture('4-tab', height: 120, shrunk: true);
      await picture('5-screens', height: 220, taps: ['bar-screens']);
      await picture('6-picture', taps: ['bar-picture']);
      await picture('7-more', height: 420, taps: ['bar-more']);
      await picture('8-restart', taps: ['bar-more', 'restart']);
    });
  }

  group('in a session', () {
    late _Core core;
    late _Session session;

    setUp(() {
      core = _Core();
      platformFFI.setBindingForTesting(core);
      initSharedStates(_id);
      session = _Session()..peer();
      stateGlobal.fullscreen.value = false;
    });
    tearDown(() => removeSharedStates(_id));

    Future<void> open(
      WidgetTester tester, {
      bool hindi = false,
      Size size = const Size(1280, 700),
    }) async {
      await tester.pumpWidget(const SizedBox());
      await show(
        tester,
        SessionBar(
          id: _id,
          ffi: session,
          state: ToolbarState(),
          memory: memory,
          words: Words(hindi),
        ),
        size: size,
        hindi: hindi,
      );
      await tester.pump();
    }

    Future<List<String>> more(WidgetTester tester) async {
      await tester.tap(_byKey('bar-more'));
      await tester.pump();
      final shown = [
        for (final key in [
          'fullscreen',
          'ctrl-alt-del',
          'elevate',
          'paste',
          'refresh',
          'restart',
        ])
          if (_byKey(key).evaluate().isNotEmpty) key
      ];
      await tester.tap(_byKey('bar-more'));
      await tester.pump();
      return shown;
    }

    const all = [
      'fullscreen',
      'ctrl-alt-del',
      'paste',
      'refresh',
      'restart',
    ];

    barTest('what More offers, by platform and permission', (tester) async {
      await open(tester);
      expect(await more(tester), all);

      session.peer(sas: false);
      await open(tester);
      expect(await more(tester),
          ['fullscreen', 'elevate', 'paste', 'refresh', 'restart']);

      session.peer(platform: kPeerPlatformMacOS, sas: false);
      await open(tester);
      expect(await more(tester), ['fullscreen', 'paste', 'refresh', 'restart']);

      session.peer(platform: kPeerPlatformLinux, sas: false);
      await open(tester);
      expect(await more(tester), all);

      session.peer(platform: kPeerPlatformAndroid, sas: false);
      await open(tester);
      expect(await more(tester), ['fullscreen', 'refresh']);

      session.peer();
      session.ffiModel.permissions['restart'] = false;
      await open(tester);
      expect(await more(tester),
          ['fullscreen', 'ctrl-alt-del', 'paste', 'refresh']);

      session.ffiModel.permissions
        ..clear()
        ..['keyboard'] = false;
      session.peer(sas: false);
      await open(tester);
      expect(await more(tester), ['fullscreen', 'refresh', 'restart']);

      session.ffiModel.permissions.clear();
      session.ffiModel.viewOnly = true;
      session.peer();
      await open(tester);
      expect(await more(tester), ['fullscreen', 'refresh', 'restart']);

      session.ffiModel.viewOnly = false;
      core.builtIn[kOptionHideToolbarSendClipboardKeystrokes] = 'Y';
      await open(tester);
      expect(await more(tester),
          ['fullscreen', 'ctrl-alt-del', 'refresh', 'restart']);
    });

    barTest('a permission taken back in the middle goes at once',
        (tester) async {
      await open(tester);
      expect(_byKey('bar-files'), findsOneWidget);
      await tester.tap(_byKey('bar-more'));
      await tester.pump();
      await tester.tap(_byKey('restart'));
      await tester.pump();
      session.ffiModel.permissions
        ..['file'] = false
        ..['restart'] = false;
      session.ffiModel.changed();
      await tester.pump();
      expect(_byKey('bar-files'), findsNothing);
      expect(_byKey('ask-yes'), findsNothing);
      expect(_byKey('restart'), findsNothing);
      expect(core.calls, isEmpty);
    });

    barTest('the buttons, and nothing that is hidden in this app',
        (tester) async {
      await open(tester);
      for (final name in ['files', 'chat', 'picture', 'more', 'end']) {
        expect(_byKey('bar-$name'), findsOneWidget, reason: name);
      }
      expect(_byKey('bar-screens'), findsNothing);
      for (final word in ['camera', 'Terminal', 'tunnel', 'call', 'ecord']) {
        expect(find.textContaining(word), findsNothing);
      }
      core.builtIn[kOptionHideToolbarDisplaySettings] = 'Y';
      await open(tester);
      expect(_byKey('bar-picture'), findsNothing);
    });

    barTest('Screens only with two or more, "All" only where it works',
        (tester) async {
      session.peer(screens: 2);
      await open(tester);
      await tester.tap(_byKey('bar-screens'));
      await tester.pump();
      expect(_byKey('screen-0'), findsOneWidget);
      expect(_byKey('screen-1'), findsOneWidget);
      expect(_byKey('screen-$kAllDisplayValue'), findsOneWidget);
      await tester.tap(_byKey('screen-1'));
      await tester.pump();
      expect(core.calls, ['display [1]']);

      session.peer(screens: 2, multiWindows: false);
      await open(tester);
      await tester.tap(_byKey('bar-screens'));
      await tester.pump();
      expect(_byKey('screen-$kAllDisplayValue'), findsNothing);
    });

    barTest('each entry calls what the app always called', (tester) async {
      await open(tester);
      Future<void> tap(String key) async {
        await tester.tap(_byKey(key));
        await tester.pump();
        await tester.pump();
      }

      Future<void> choose(String button, String key) async {
        await tap(button);
        await tap(key);
      }

      await choose('bar-more', 'ctrl-alt-del');
      await choose('bar-more', 'refresh');
      await choose('bar-more', 'restart');
      await tap('ask-yes');
      expect(core.calls, ['ctrl-alt-del', 'refresh 0', 'restart']);
      core.calls.clear();

      await choose('bar-picture', 'quality-smooth');
      expect(core.calls, ['custom 25', 'fps 18']);
      core.calls.clear();
      await choose('bar-picture', 'quality-sharp');
      expect(core.calls, ['quality best', 'fps 30']);
      core.calls.clear();
      await choose('bar-picture', 'view-original');
      expect(core.calls, ['view original']);

      await tap('bar-picture');
      expect(_byKey('quality-balanced-chosen'), findsOneWidget);
      expect(_byKey('view-adaptive-chosen'), findsOneWidget);
      expect(_byKey('view-original-chosen'), findsNothing);
      await tap('bar-picture');

      await tap('bar-chat');
      expect(session.chatModel.calls, ['key $_id', 'toggle']);

      await choose('bar-more', 'fullscreen');
      expect(stateGlobal.fullscreen.value, isTrue);
      stateGlobal.fullscreen.value = false;
    });

    barTest('End closes this session', (tester) async {
      final tabs = DesktopTabController(tabType: DesktopTabType.remoteScreen);
      Get.put<DesktopTabController>(tabs);
      addTearDown(() => Get.delete<DesktopTabController>());
      final closed = <String>[];
      tabs.onRemoved = (_, key) => closed.add(key);
      tabs.state.update((state) => state!.tabs
          .add(TabInfo(key: _id, label: _id, page: const SizedBox())));
      await open(tester);
      await tester.tap(_byKey('bar-end'));
      await tester.pump(const Duration(seconds: 1));
      expect(closed, [_id]);
    });

    barTest('the name, and Good, Slow or Reconnecting', (tester) async {
      await open(tester);
      expect(find.text('Asha-PC'), findsOneWidget);
      expect(find.text('Good'), findsOneWidget);
      session.qualityMonitorModel
          .updateQualityStatus({'delay': '$slowDelay', 'codec_format': 'H264'});
      await tester.pump();
      expect(find.text('Slow'), findsOneWidget);
      session.qualityMonitorModel.updateQualityStatus({'delay': '20'});
      await tester.pump();
      expect(find.text('Good'), findsOneWidget);
      session.ffiModel.picture.sessionOver();
      await tester.pump();
      expect(find.text('Reconnecting'), findsOneWidget);
      session.ffiModel.picture
        ..connected()
        ..newFrame();
      await tester.pump();
      expect(find.text('Good'), findsOneWidget);
      core.alias = 'Front desk';
      await open(tester);
      expect(find.text('Front desk'), findsOneWidget);
    });

    barTest('a hidden or collapsed toolbar stays the way it was chosen',
        (tester) async {
      core.toggles.add(kOptionCollapseToolbar);
      await open(tester);
      expect(_byKey('session-tab'), findsOneWidget);
      core.toggles.add(kOptionHideToolbar);
      memory.dispose();
      memory = SessionBarMemory();
      await open(tester);
      expect(_byKey('session-tab'), findsNothing);
      expect(_byKey('session-bar'), findsNothing);
    });
  });
}
