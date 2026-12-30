import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart' as app
    show OverlayDialogManager, isMacOS;
import 'package:flutter_hbb/common/shared_state.dart';
import 'package:flutter_hbb/common/widgets/overlay.dart';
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
import 'package:flutter_hbb/models/input_model.dart';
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
  final local = <String, String>{};

  @override
  int versionToNumber({required String v, dynamic hint}) =>
      v.split('.').fold(0, (number, part) => number * 1000 + int.parse(part));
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
  String getLocalFlutterOption({required String k, dynamic hint}) =>
      local[k] ?? '';
  @override
  Future<void> setLocalFlutterOption({
    required String k,
    required String v,
    dynamic hint,
  }) async =>
      local[k] = v;
  @override
  Future<void> sessionToggleOption({
    required UuidValue sessionId,
    required String value,
    dynamic hint,
  }) async {
    calls.add('toggle $value');
    if (!toggles.remove(value)) toggles.add(value);
  }

  @override
  String mainGetLocalOption({required String key, dynamic hint}) => '';
  @override
  bool sessionGetToggleOptionSync({
    required UuidValue sessionId,
    required String arg,
    dynamic hint,
  }) =>
      toggles.contains(arg);
  @override
  String? sessionGetReverseMouseWheelSync({
    required UuidValue sessionId,
    dynamic hint,
  }) =>
      '';
  @override
  String mainGetUserDefaultOption({required String key, dynamic hint}) => '';
  @override
  bool mainCurrentIsWayland({dynamic hint}) => false;
  @override
  Future<void> sessionReconnect({
    required UuidValue sessionId,
    required bool forceRelay,
    dynamic hint,
  }) async =>
      calls.add('reconnect');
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
  void setViewOnly(String id, bool value) {
    viewOnly = value;
    notifyListeners();
  }

  @override
  void setShowMyCursor(bool value) {}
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

class _Input extends Fake implements InputModel {
  @override
  final relativeMouseMode = false.obs;
  @override
  bool get isRelativeMouseModeSupported => false;
  @override
  bool setRelativeMouseMode(bool enabled) {
    relativeMouseMode.value = enabled;
    return true;
  }
}

/// With the app's own model of the other computer, for what that model does itself.
class _Reconnecting extends Fake implements FFI {
  @override
  var closed = false;
  @override
  var id = _id;
  @override
  final sessionId = UuidValue(Uuid.NAMESPACE_URL);
  @override
  late final FfiModel ffiModel = FfiModel(WeakReference(this));
  @override
  final inputModel = _Input();
  @override
  void forgetPicture() {}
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
  @override
  final _Input inputModel = _Input();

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
  const _Bar(
    this.calls,
    this.memory, {
    this.name = 'Asha',
    this.status,
    this.place = 0.5,
    this.onPlaced,
  });

  final ValueNotifier<PeerStatus>? status;
  final double place;
  final ValueChanged<double>? onPlaced;

  final List<String> calls;
  final SessionBarMemory memory;
  final String name;

  @override
  Widget build(BuildContext context) {
    final words = Words.of(context);
    BarChoice choice(String key, String label, {bool? chosen}) => BarChoice(
          key: key,
          label: label,
          selected: chosen,
          onTap: () => calls.add(key),
        );
    return SessionBarView(
      name: name,
      status: status ??
          ValueNotifier(
              const PeerStatus(PeerState.good, 'Delay: 34 ms\nCodec: H265')),
      memory: memory,
      place: place,
      onPlaced: onPlaced,
      screens: [choice('screen-0', '1'), choice('screen-1', '2')],
      onFiles: () => calls.add('files'),
      onChat: (_) => calls.add('chat'),
      picture: () async => [
        [
          choice('quality-smooth', words.smooth, chosen: false),
          choice('quality-balanced', words.balanced, chosen: true),
          choice('quality-sharp', words.sharp, chosen: false),
        ],
        [
          choice('view-adaptive', words.fit, chosen: true),
          choice('view-original', words.actualSize, chosen: false),
        ],
      ],
      more: () => [
        choice('fullscreen', words.fullScreen),
        choice('watch-only', words.watchOnly, chosen: true),
        choice('mute', words.muteSound, chosen: false),
        choice('swap-keys', words.swapKeys, chosen: false),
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
    ValueNotifier<PeerStatus>? status,
    double place = 0.5,
    ValueChanged<double>? onPlaced,
  }) =>
      show(
        tester,
        _Bar(
          calls,
          memory,
          name: name,
          status: status,
          place: place,
          onPlaced: onPlaced,
        ),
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

  barTest('a list opens under its button, and stays inside the window',
      (tester) async {
    for (final width in [1280.0, 1000.0, 400.0]) {
      for (final place in [0.0, 0.5, 1.0]) {
        await tester.pumpWidget(const SizedBox());
        memory.dispose();
        memory = SessionBarMemory();
        await bar(tester, width: width, place: place);
        for (final name in ['screens', 'picture', 'more']) {
          await tester.tap(_byKey('bar-$name'));
          await tester.pump();
          final reason = '$width at $place: $name';
          final panel = tester.getRect(_byKey('session-panel'));
          final button = tester.getRect(_byKey('bar-$name'));
          expect(panel.left, greaterThanOrEqualTo(8), reason: reason);
          expect(panel.right, lessThanOrEqualTo(width - 8), reason: reason);
          expect(panel.top, greaterThan(button.bottom), reason: reason);
          final half = panel.width / 2;
          final middle =
              button.center.dx.clamp(8 + half, width - 8 - half).toDouble();
          expect(panel.center.dx, closeTo(middle, 1), reason: reason);
          await tester.tap(_byKey('bar-$name'));
          await tester.pump();
        }
      }
    }
  });

  barTest('an open list follows when the window changes', (tester) async {
    await bar(tester);
    await tester.tap(_byKey('bar-picture'));
    await tester.pump();
    tester.view.physicalSize = const Size(900, 700) * 2;
    await tester.pump();
    await tester.pump();
    expect(
      tester.getCenter(_byKey('session-panel')).dx,
      closeTo(tester.getCenter(_byKey('bar-picture')).dx, 1),
    );
  });

  for (final hindi in [false, true]) {
    barTest('${hindi ? 'Hindi' : 'English'}: nothing moves with the word',
        (tester) async {
      final status = ValueNotifier(const PeerStatus(PeerState.good));
      await bar(tester, status: status, hindi: hindi);
      List<Rect> places() => [
            tester.getRect(_byKey('session-bar')),
            tester.getRect(_byKey('peer-name')),
            for (final name in _buttons) tester.getRect(_byKey('bar-$name')),
          ];
      final good = places();
      for (final state in PeerState.values) {
        status.value = PeerStatus(state);
        await tester.pump();
        expect(places(), good, reason: '$state');
      }
    });
  }

  barTest('the name takes the room it needs, up to a most', (tester) async {
    Future<double> width(String name) async {
      await tester.pumpWidget(const SizedBox());
      await bar(tester, name: name);
      return tester.getSize(_byKey('session-bar')).width;
    }

    final short = await width('Asha');
    final long = await width('Reception desk PC');
    final longer = await width('Reception desk computer on the second floor');
    final longest =
        await width('Reception desk computer on the second floor ' * 3);
    expect(long, greaterThan(short));
    expect(longest, longer);
  });

  /// As a hand does it: down, along in small steps, up.
  Future<void> drag(WidgetTester tester, Finder from, double by) async {
    final mouse = await tester.startGesture(
      tester.getCenter(from),
      kind: PointerDeviceKind.mouse,
    );
    for (var i = 0; i < 10; i++) {
      await mouse.moveBy(Offset(by / 10, 0));
      await tester.pump();
    }
    await mouse.up();
    await tester.pump();
  }

  barTest('dragged along the top edge, never outside, and no press',
      (tester) async {
    final saved = <double>[];
    await bar(tester, onPlaced: saved.add);
    final start = tester.getRect(_byKey('session-bar'));
    await drag(tester, _byKey('bar-files'), 100);
    var now = tester.getRect(_byKey('session-bar'));
    expect(now.left, closeTo(start.left + 100, 1));
    expect(now.top, start.top);
    await drag(tester, _byKey('bar-end'), -3000);
    expect(tester.getRect(_byKey('session-bar')).left, 8);
    await drag(tester, _byKey('peer-name'), 3000);
    expect(tester.getRect(_byKey('session-bar')).right, 1272);
    await drag(tester, _byKey('bar-more'), -200);
    expect(calls, isEmpty);
    expect(_byKey('session-panel'), findsNothing);
    expect(saved, hasLength(4));
    expect(saved[1], 0);
    expect(saved[2], 1);
    // An unsteady hand still presses.
    await drag(tester, _byKey('bar-files'), 4);
    expect(calls, ['files']);
    expect(saved, hasLength(4));
  });

  barTest('the tab keeps the place, can be dragged, and so can the bar after',
      (tester) async {
    final saved = <double>[];
    await bar(tester, place: 1, onPlaced: saved.add);
    await tester.pump(SessionBarMemory.openFor);
    expect(tester.getRect(_byKey('session-tab')).right, 1272);
    await drag(tester, _byKey('open-bar'), -3000);
    expect(_byKey('session-tab'), findsOneWidget);
    expect(tester.getRect(_byKey('session-tab')).left, 8);
    await drag(tester, _byKey('bar-end'), 0);
    expect(calls, ['end']);
    expect(saved, [0]);
    await tester.tap(_byKey('open-bar'));
    await tester.pump();
    expect(tester.getRect(_byKey('session-bar')).left, 8);
    // Built anew, the page still has it where it was left.
    await tester.pumpWidget(const SizedBox());
    await bar(tester, place: 0.5);
    expect(tester.getRect(_byKey('session-bar')).left, 8);
  });

  barTest('the name block stands at the left, whatever the word',
      (tester) async {
    final status = ValueNotifier(const PeerStatus(PeerState.good));
    await bar(tester, status: status);
    for (final state in PeerState.values) {
      status.value = PeerStatus(state);
      await tester.pump();
      final card = tester.getRect(_byKey('session-bar'));
      expect(tester.getRect(_byKey('peer-name')).left - card.left,
          lessThanOrEqualTo(13));
    }
  });

  barTest('the list of screens is as wide as its content', (tester) async {
    await bar(tester);
    await tester.tap(_byKey('bar-screens'));
    await tester.pump();
    final panel = tester.getRect(_byKey('session-panel'));
    final first = tester.getRect(_byKey('screen-0'));
    final last = tester.getRect(_byKey('screen-1'));
    expect(panel.width, closeTo(last.right - first.left + 12, 1));
    await tester.tap(_byKey('bar-more'));
    await tester.pump();
    expect(tester.getSize(_byKey('session-panel')).width, 262);
  });

  barTest('a two-finger swipe over the bar does not move it', (tester) async {
    final saved = <double>[];
    await bar(tester, onPlaced: saved.add);
    final start = tester.getRect(_byKey('session-bar'));
    for (final on in ['bar-files', 'peer-name', 'bar-end']) {
      final at = tester.getCenter(_byKey(on));
      final pad = await tester.createGesture(kind: PointerDeviceKind.trackpad);
      await pad.panZoomStart(at);
      for (var i = 1; i <= 10; i++) {
        await pad.panZoomUpdate(at, pan: Offset(20.0 * i, 0));
        await tester.pump();
      }
      await pad.panZoomEnd();
      await tester.pump();
    }
    expect(tester.getRect(_byKey('session-bar')), start);
    expect(saved, isEmpty);
    expect(calls, isEmpty);
  });

  barTest('End: a 4 px wobble presses it, 8 px moves the bar', (tester) async {
    final saved = <double>[];
    await bar(tester, onPlaced: saved.add);
    final start = tester.getRect(_byKey('session-bar'));
    for (final by in [4.0, -4.0]) {
      await drag(tester, _byKey('bar-end'), by);
    }
    expect(calls, ['end', 'end']);
    expect(tester.getRect(_byKey('session-bar')), start);
    await drag(tester, _byKey('bar-end'), 8);
    expect(calls, ['end', 'end']);
    expect(
        tester.getRect(_byKey('session-bar')).left, closeTo(start.left + 8, 1));
    expect(saved, hasLength(1));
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
      for (final (width, at) in [(1000.0, ''), (400.0, '-400')]) {
        await picture('5-screens$at',
            width: width, height: 220, taps: ['bar-screens']);
        await picture('6-picture$at',
            width: width, height: 320, taps: ['bar-picture']);
        await picture('7-more$at',
            width: width, height: 500, taps: ['bar-more']);
        await picture('8-restart$at',
            width: width, height: 320, taps: ['bar-more', 'restart']);
      }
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
      ToolbarState? state,
    }) async {
      await tester.pumpWidget(const SizedBox());
      await show(
        tester,
        SessionBar(
          id: _id,
          ffi: session,
          state: state ?? ToolbarState(),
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
          'watch-only',
          'mute',
          'swap-keys',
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

    /// The app offers the swap between a Mac and any other computer, whichever this is.
    List<String> swap([String theirs = kPeerPlatformWindows]) =>
        app.isMacOS != (theirs == kPeerPlatformMacOS) ? ['swap-keys'] : [];

    List<String> all([String theirs = kPeerPlatformWindows]) => [
          'fullscreen',
          'watch-only',
          'mute',
          ...swap(theirs),
          'ctrl-alt-del',
          'paste',
          'refresh',
          'restart',
        ];

    barTest('what More offers, by platform and permission', (tester) async {
      const start = ['fullscreen', 'watch-only', 'mute'];
      await open(tester);
      expect(await more(tester), all());

      session.peer(sas: false);
      await open(tester);
      expect(await more(tester),
          [...start, ...swap(), 'elevate', 'paste', 'refresh', 'restart']);

      session.peer(platform: kPeerPlatformMacOS, sas: false);
      await open(tester);
      expect(await more(tester), [
        ...start,
        ...swap(kPeerPlatformMacOS),
        'paste',
        'refresh',
        'restart'
      ]);

      session.peer(platform: kPeerPlatformLinux, sas: false);
      await open(tester);
      expect(await more(tester), all(kPeerPlatformLinux));

      session.peer(platform: kPeerPlatformAndroid, sas: false);
      await open(tester);
      expect(await more(tester),
          [...start, ...swap(kPeerPlatformAndroid), 'refresh']);

      session.peer();
      session.ffiModel.permissions['restart'] = false;
      await open(tester);
      expect(await more(tester),
          [...start, ...swap(), 'ctrl-alt-del', 'paste', 'refresh']);

      session.ffiModel.permissions
        ..clear()
        ..['keyboard'] = false;
      session.peer(sas: false);
      await open(tester);
      expect(await more(tester), ['fullscreen', 'mute', 'refresh', 'restart']);

      session.ffiModel.permissions.clear();
      session.ffiModel.viewOnly = true;
      session.peer();
      await open(tester);
      expect(await more(tester), [...start, 'refresh', 'restart']);

      session.ffiModel.viewOnly = false;
      core.builtIn[kOptionHideToolbarSendClipboardKeystrokes] = 'Y';
      await open(tester);
      expect(await more(tester),
          [...start, ...swap(), 'ctrl-alt-del', 'refresh', 'restart']);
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

    barTest('the other computer gets all the mouse does beside the bar',
        (tester) async {
      final got = <String>[];
      await show(
        tester,
        Stack(
          fit: StackFit.expand,
          children: [
            // In place of the other computer's picture.
            MouseRegion(
              onHover: (_) => got.add('hover'),
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (event) => got
                    .add(event.buttons == kSecondaryButton ? 'right' : 'down'),
                onPointerMove: (_) => got.add('move'),
                onPointerUp: (_) => got.add('up'),
                onPointerSignal: (event) {
                  if (event is PointerScrollEvent) got.add('wheel');
                },
              ),
            ),
            SessionBar(
              id: _id,
              ffi: session,
              state: ToolbarState(),
              memory: memory,
              words: Words.english,
            ),
          ],
        ),
        size: const Size(1280, 700),
      );
      await tester.pump();
      expect(_byKey('session-bar'), findsOneWidget);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(5, 650));
      addTearDown(mouse.removePointer);
      final wheel = TestPointer(9, PointerDeviceKind.mouse);
      for (final place in [
        const Offset(30, 600),
        const Offset(640, 350),
        const Offset(20, 20),
        const Offset(1260, 20),
      ]) {
        got.clear();
        await mouse.moveTo(place);
        await tester.tapAt(place, kind: PointerDeviceKind.mouse);
        await tester.tapAt(place,
            kind: PointerDeviceKind.mouse, buttons: kSecondaryButton);
        await tester.sendEventToBinding(wheel.hover(place));
        await tester.sendEventToBinding(wheel.scroll(const Offset(0, 40)));
        final held =
            await tester.startGesture(place, kind: PointerDeviceKind.mouse);
        await held.moveBy(const Offset(40, 30));
        await held.up();
        await tester.pump();
        expect(
          got.toSet(),
          {'hover', 'down', 'right', 'up', 'wheel', 'move'},
          reason: '$place',
        );
      }

      // With a list open, a press outside closes it and still arrives.
      await tester.tap(_byKey('bar-more'));
      await tester.pump();
      got.clear();
      await tester.tapAt(const Offset(100, 600));
      await tester.pump();
      expect(_byKey('session-panel'), findsNothing);
      expect(got, containsAll(['down', 'up']));
    });

    barTest('relative mouse mode leaves the tab, and End', (tester) async {
      final tabs = DesktopTabController(tabType: DesktopTabType.remoteScreen);
      Get.put<DesktopTabController>(tabs);
      addTearDown(() => Get.delete<DesktopTabController>());
      final closed = <String>[];
      tabs.onRemoved = (_, key) => closed.add(key);
      tabs.state.update((state) => state!.tabs
          .add(TabInfo(key: _id, label: _id, page: const SizedBox())));
      await open(tester);
      await tester.tap(_byKey('bar-more'));
      await tester.pump();
      session.inputModel.relativeMouseMode.value = true;
      await tester.pump();
      expect(_byKey('session-tab'), findsOneWidget);
      expect(_byKey('session-panel'), findsNothing);
      expect(_byKey('bar-end').hitTestable(), findsOneWidget);

      session.inputModel.relativeMouseMode.value = false;
      await tester.pump();
      expect(_byKey('session-bar'), findsOneWidget);
      expect(_byKey('session-panel'), findsNothing);

      session.inputModel.relativeMouseMode.value = true;
      await tester.pump();
      await tester.tap(_byKey('bar-end'));
      await tester.pump(const Duration(seconds: 1));
      expect(closed, [_id]);
    });

    barTest('"Connecting…" has its own Cancel, which ends the session',
        (tester) async {
      final tabs = DesktopTabController(tabType: DesktopTabType.remoteScreen);
      Get.put<DesktopTabController>(tabs);
      addTearDown(() => Get.delete<DesktopTabController>());
      final closed = <String>[];
      tabs.onRemoved = (_, key) => closed.add(key);
      tabs.state.update((state) => state!.tabs
          .add(TabInfo(key: _id, label: _id, page: const SizedBox())));
      final lost = _Reconnecting();
      final over = BlockableOverlayState();
      final dialogs = app.OverlayDialogManager()..setOverlayState(over);
      // As the remote page stacks them: dialogs cover the page and its bar.
      await show(
        tester,
        BlockableOverlay(
          state: over,
          underlying: SessionBar(
            id: _id,
            ffi: session,
            state: ToolbarState(),
            memory: memory,
            words: Words.english,
          ),
        ),
        size: const Size(1280, 700),
      );
      await tester.pump();
      lost.ffiModel.reconnect(dialogs, lost.sessionId, false);
      await tester.pump(const Duration(seconds: 1));
      expect(core.calls, ['reconnect']);
      expect(_byKey('bar-end').hitTestable(), findsNothing);
      await tester.tap(find.text('Cancel'));
      await tester.pump(const Duration(seconds: 1));
      expect(closed, [_id]);
    });

    barTest('"Mute sound": the app\'s option, where there is sound',
        (tester) async {
      await open(tester);
      Future<void> tap(String key) async {
        await tester.tap(_byKey(key));
        await tester.pump();
      }

      await tap('bar-more');
      expect(_byKey('mute-chosen'), findsNothing);
      await tap('mute');
      expect(core.calls, ['toggle disable-audio']);
      await tap('bar-more');
      expect(_byKey('mute-chosen'), findsOneWidget);
      await tap('bar-more');

      for (final block in <void Function()>[
        () => session.ffiModel.permissions['audio'] = false,
        () => core.builtIn[kOptionHideToolbarDisplaySettings] = 'Y',
      ]) {
        session.ffiModel.permissions.clear();
        core.builtIn.clear();
        block();
        await open(tester);
        await tap('bar-more');
        expect(_byKey('mute'), findsNothing);
        await tap('bar-more');
      }
    });

    barTest('"Swap Ctrl and Cmd": only between a Mac and another computer',
        (tester) async {
      final other = app.isMacOS ? kPeerPlatformWindows : kPeerPlatformMacOS;
      final same = app.isMacOS ? kPeerPlatformMacOS : kPeerPlatformWindows;
      Future<void> tap(String key) async {
        await tester.tap(_byKey(key));
        await tester.pump();
      }

      session.peer(platform: other);
      await open(tester);
      await tap('bar-more');
      expect(_byKey('swap-keys'), findsOneWidget);
      expect(_byKey('swap-keys-chosen'), findsNothing);
      await tap('swap-keys');
      expect(core.calls, ['toggle allow_swap_key']);
      await tap('bar-more');
      expect(_byKey('swap-keys-chosen'), findsOneWidget);
      await tap('bar-more');

      for (final block in <void Function()>[
        () => session.peer(platform: same),
        () => session.ffiModel.viewOnly = true,
        () => session.ffiModel.permissions['keyboard'] = false,
        () => core.builtIn[kOptionHideToolbarKeyboardSettings] = 'Y',
      ]) {
        session.peer(platform: other);
        session.ffiModel.viewOnly = false;
        session.ffiModel.permissions.clear();
        core.builtIn.clear();
        block();
        await open(tester);
        await tap('bar-more');
        expect(_byKey('swap-keys'), findsNothing);
        await tap('bar-more');
      }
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
      Future<void> delay(int ms) async {
        session.qualityMonitorModel.updateQualityStatus({'delay': '$ms'});
        await tester.pump();
      }

      // A short hiccup, however often, changes nothing.
      for (var time = 0; time < 3; time++) {
        await delay(slowDelay + 200);
        await tester.pump(const Duration(seconds: 2));
        expect(find.text('Good'), findsOneWidget);
        await delay(20);
        await tester.pump(const Duration(seconds: 2));
        expect(find.text('Slow'), findsNothing);
      }
      await delay(slowDelay);
      await tester.pump(const Duration(seconds: 1));
      await delay(slowDelay + 50);
      await tester.pump(const Duration(milliseconds: 1900));
      expect(find.text('Good'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Slow'), findsOneWidget);
      await delay(20);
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

    barTest('"Hide Toolbar" shrinks to the tab, so End stays', (tester) async {
      final state = ToolbarState();
      await open(tester, state: state);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      // Also at once under the pointer, with a list open.
      await mouse.addPointer(location: const Offset(30, 600));
      await mouse.moveTo(tester.getCenter(_byKey('bar-more')));
      await tester.tap(_byKey('bar-more'));
      await tester.pump();
      await state.switchHide(session.sessionId);
      await tester.pump();
      expect(_byKey('session-tab'), findsOneWidget);
      expect(_byKey('session-panel'), findsNothing);
      expect(_byKey('bar-end').hitTestable(), findsOneWidget);
      // It can still be opened from there, and hidden again.
      await tester.tap(_byKey('open-bar'));
      await tester.pump();
      expect(_byKey('session-bar'), findsOneWidget);
      await state.switchHide(session.sessionId);
      await tester.pump();
      expect(_byKey('session-bar'), findsOneWidget);
      await state.switchHide(session.sessionId);
      await tester.pump();
      expect(_byKey('session-tab'), findsOneWidget);
    });

    barTest('a hidden or collapsed toolbar starts as the tab', (tester) async {
      for (final option in [kOptionCollapseToolbar, kOptionHideToolbar]) {
        core.toggles
          ..clear()
          ..add(option);
        memory.dispose();
        memory = SessionBarMemory();
        await open(tester);
        expect(_byKey('session-tab'), findsOneWidget, reason: option);
        expect(_byKey('bar-end'), findsOneWidget, reason: option);
      }
    });

    barTest('an old pin does not keep the bar open', (tester) async {
      core.local[kOptionRemoteMenubarState] = '{"pin":true}';
      await open(tester);
      await tester.pump(SessionBarMemory.openFor);
      expect(_byKey('session-tab'), findsOneWidget);
    });

    barTest('the place is kept for the next session', (tester) async {
      await open(tester);
      final start = tester.getRect(_byKey('session-bar'));
      await drag(tester, _byKey('bar-files'), -200);
      final left = tester.getRect(_byKey('session-bar')).left;
      expect(left, closeTo(start.left - 200, 1));
      expect(core.calls, isEmpty);
      memory.dispose();
      memory = SessionBarMemory();
      await open(tester);
      expect(tester.getRect(_byKey('session-bar')).left, closeTo(left, 1));
    });

    barTest('"Watch only": the view-only option, ticked, and its checks',
        (tester) async {
      await open(tester);
      Future<void> tap(String key) async {
        await tester.tap(_byKey(key));
        await tester.pump();
        await tester.pump();
      }

      await tap('bar-more');
      expect(_byKey('watch-only'), findsOneWidget);
      expect(_byKey('watch-only-chosen'), findsNothing);
      await tap('watch-only');
      expect(core.calls, ['toggle $kOptionToggleViewOnly']);
      expect(session.ffiModel.viewOnly, isTrue);
      await tap('bar-more');
      expect(_byKey('watch-only-chosen'), findsOneWidget);
      expect(_byKey('paste'), findsNothing);
      await tap('watch-only');
      expect(session.ffiModel.viewOnly, isFalse);

      for (final block in <void Function()>[
        () => session.ffiModel.permissions['keyboard'] = false,
        () => session.ffiModel.pi.version = '1.1.9',
        () => core.builtIn[kOptionHideToolbarKeyboardSettings] = 'Y',
      ]) {
        session.ffiModel.permissions.clear();
        session.peer();
        core.builtIn.clear();
        block();
        await open(tester);
        await tap('bar-more');
        expect(_byKey('watch-only'), findsNothing);
        await tap('bar-more');
      }
    });
  });
}
