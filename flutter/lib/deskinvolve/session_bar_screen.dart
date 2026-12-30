import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/shared_state.dart';
import 'package:flutter_hbb/common/widgets/dialog.dart';
import 'package:flutter_hbb/common/widgets/toolbar.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/desktop/widgets/remote_toolbar.dart'
    show ToolbarState;
import 'package:flutter_hbb/models/chat_model.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/state_model.dart';
import 'package:get/get.dart';

import 'app.dart';
import 'look.dart';
import 'quality.dart';
import 'session_bar_view.dart';
import 'words.dart';

/// From this delay on, in milliseconds, the connection is called slow, once it has lasted
/// [slowAfter]: the word must not flicker.
const slowDelay = 300;
const slowAfter = Duration(seconds: 3);

/// Where the bar was dragged to, kept for every later session.
const _placeOption = 'session-bar-place';

/// The bar of one session. It only asks and calls what the app's menus always did.
class SessionBar extends StatefulWidget {
  const SessionBar({
    super.key,
    required this.id,
    required this.ffi,
    required this.state,
    required this.memory,
    this.words,
  });

  final String id;
  final FFI ffi;
  final ToolbarState state;
  final SessionBarMemory memory;

  /// The chosen language, unless a test says.
  final Words? words;

  @override
  State<SessionBar> createState() => _SessionBarState();
}

class _SessionBarState extends State<SessionBar> {
  late final _status = ValueNotifier(_read());
  late final Worker _hidden;
  late final Worker _hide;
  Timer? _slowing;
  var _slow = false;
  late final _place =
      double.tryParse(bind.getLocalFlutterOption(k: _placeOption))
          ?.clamp(0.0, 1.0);

  FFI get ffi => widget.ffi;
  String get id => widget.id;

  @override
  void initState() {
    super.initState();
    ffi.qualityMonitorModel.addListener(_update);
    _hidden = ever(ffi.ffiModel.picture.hidden, (_) => _update());
    // "Hide Toolbar" leaves the small tab, so that End stays in sight.
    _hide = ever(widget.state.hide, (bool hide) {
      hide ? widget.memory.shrink() : widget.memory.open();
    });
    widget.state.init(ffi.sessionId);
  }

  @override
  void dispose() {
    ffi.qualityMonitorModel.removeListener(_update);
    _hidden.dispose();
    _hide.dispose();
    _slowing?.cancel();
    _status.dispose();
    super.dispose();
  }

  void _update() => _status.value = _read();

  PeerStatus _read() {
    final words = widget.words ?? currentWords();
    // Covered from the end of a connection until the first picture of the next.
    if (ffi.ffiModel.picture.hidden.value) {
      _slowing?.cancel();
      _slowing = null;
      _slow = false;
      return const PeerStatus(PeerState.reconnecting);
    }
    final data = ffi.qualityMonitorModel.data;
    final delay = int.tryParse(data.delay ?? '');
    final codec = data.codecFormat;
    if (delay != null && delay >= slowDelay) {
      _slowing ??= Timer(slowAfter, () {
        _slow = true;
        _update();
      });
    } else {
      _slowing?.cancel();
      _slowing = null;
      _slow = false;
    }
    return PeerStatus(
      _slow ? PeerState.slow : PeerState.good,
      [
        if (delay != null) words.delay('$delay'),
        if (codec != null) words.codec(codec),
      ].join('\n'),
    );
  }

  String get _name => [
        bind.mainGetPeerOptionSync(id: id, key: 'alias'),
        ffi.ffiModel.pi.hostname,
        ffi.ffiModel.pi.username,
      ].firstWhere(
        (name) => name.trim().isNotEmpty,
        orElse: () => Look.grouped(id),
      );

  @override
  Widget build(BuildContext context) => Obx(() {
        final pi = ffi.ffiModel.pi;
        if (!widget.state.initialized.value || pi.isSet.isFalse) {
          return const SizedBox.shrink();
        }
        return OurScreen(
          words: widget.words ?? currentWords(),
          background: Colors.transparent,
          // Permissions change in the middle of a session.
          child: AnimatedBuilder(
            animation: ffi.ffiModel,
            builder: (context, _) => Obx(() => _bar(context)),
          ),
        );
      });

  Widget _bar(BuildContext context) {
    final words = Words.of(context);
    final model = ffi.ffiModel;
    final menu = toolbarControls(context, id, ffi);
    TTextMenu? entry(String name) => menu
        .where((item) => item.name == name || item.actionId == name)
        .firstOrNull;
    final files =
        model.permissions['file'] == false ? null : entry('files')?.onPressed;
    return SessionBarView(
      name: _name,
      status: _status,
      memory: widget.memory,
      startShrunk: widget.state.hide.value || widget.state.collapse.value,
      // The mouse is the other computer's then, but End stays in sight.
      tabOnly: ffi.inputModel.relativeMouseMode.value,
      place: _place ?? 0.5,
      onPlaced: (place) =>
          bind.setLocalFlutterOption(k: _placeOption, v: '$place'),
      screens: _screens(words),
      onFiles: files,
      onChat: _chat,
      unread: UnreadChatCountState.find(id).value > 0,
      picture:
          bind.mainGetBuildinOption(key: kOptionHideToolbarDisplaySettings) ==
                  'Y'
              ? null
              : () => _picture(context, words),
      // Called again whenever the list is drawn, with what is allowed by then.
      more: () => _more(context, words),
      onEnd: () async {
        if (await showConnEndAuditDialogCloseCanceled(ffi: ffi)) return;
        closeConnection(id: id);
      },
    );
  }

  List<BarChoice>? _screens(Words words) {
    final pi = ffi.ffiModel.pi;
    final privacy = PrivacyModeState.find(id).value;
    if (pi.displaysCount.value < 2 ||
        (privacy.isNotEmpty && !allowDisplaySwitchInPrivacyMode(pi, privacy))) {
      return null;
    }
    final current = CurrentDisplayState.find(id).value;
    BarChoice choice(int display, String label) => BarChoice(
          key: 'screen-$display',
          label: label,
          selected: display == current,
          onTap: () {
            if (display == CurrentDisplayState.find(id).value) return;
            if (pi.isSupportMultiDisplay &&
                bind.sessionGetDisplaysAsIndividualWindows(
                        sessionId: ffi.sessionId) ==
                    'Y') {
              openMonitorInNewTabOrWindow(display, ffi.id, pi);
            } else {
              openMonitorInTheSameTab(display, ffi, pi);
            }
          },
        );
    return [
      for (var i = 0; i < pi.displays.length; i++) choice(i, '${i + 1}'),
      if (!isWeb && pi.isSupportMultiDisplay)
        choice(kAllDisplayValue, words.allScreens),
    ];
  }

  void _chat(Offset below) {
    ffi.chatModel.changeCurrentKey(MessageKey(ffi.id, ChatModel.clientModeID));
    ffi.chatModel.toggleChatOverlay(chatInitPos: below);
  }

  Future<List<List<BarChoice>>> _picture(
      BuildContext context, Words words) async {
    final sessionId = ffi.sessionId;
    final chosen = await bind.sessionGetImageQuality(sessionId: sessionId);
    if (!context.mounted) return const [];
    final views = await toolbarViewStyle(context, id, ffi);
    BarChoice quality(Quality quality, String label) => BarChoice(
          key: 'quality-${quality.name}',
          label: label,
          selected: quality.options['image_quality'] == chosen,
          onTap: () async {
            final value = quality.options['image_quality']!;
            if (value == kRemoteImageQualityCustom) {
              await bind.sessionSetCustomImageQuality(
                sessionId: sessionId,
                value: int.parse(quality.options['custom_image_quality']!),
              );
            } else {
              await bind.sessionSetImageQuality(
                  sessionId: sessionId, value: value);
            }
            // Also back up again after "Smooth".
            await bind.sessionSetCustomFps(
              sessionId: sessionId,
              fps: int.parse(quality.options['custom-fps']!),
            );
          },
        );
    return [
      [
        quality(Quality.smooth, words.smooth),
        quality(Quality.balanced, words.balanced),
        quality(Quality.sharp, words.sharp),
      ],
      [
        for (final (value, label) in [
          (kRemoteViewStyleAdaptive, words.fit),
          (kRemoteViewStyleOriginal, words.actualSize),
        ])
          for (final view in views.where((view) => view.value == value))
            BarChoice(
              key: 'view-$value',
              label: label,
              selected: view.groupValue == value,
              onTap: () => view.onChanged?.call(value),
            ),
      ],
    ];
  }

  /// "View Mode" of the keyboard menu, with what that menu asks for.
  BarChoice? _watch(Words words) {
    final model = ffi.ffiModel;
    if (ffi.connType != ConnType.defaultConn ||
        !model.keyboard ||
        versionCmp(model.pi.version, '1.2.0') < 0 ||
        bind.mainGetBuildinOption(key: kOptionHideToolbarKeyboardSettings) ==
            'Y') {
      return null;
    }
    return BarChoice(
      key: 'watch-only',
      label: words.watchOnly,
      selected: model.viewOnly,
      onTap: () async {
        final sessionId = ffi.sessionId;
        final wanted = !model.viewOnly;
        await bind.sessionToggleOption(
            sessionId: sessionId, value: kOptionToggleViewOnly);
        final viewOnly = await bind.sessionGetToggleOption(
            sessionId: sessionId, arg: kOptionToggleViewOnly);
        model.setViewOnly(id, viewOnly ?? wanted);
        final cursor = await bind.sessionGetToggleOption(
            sessionId: sessionId, arg: kOptionToggleShowMyCursor);
        model.setShowMyCursor(cursor ?? wanted);
      },
    );
  }

  /// "Mute" of the display menu, where there is sound.
  BarChoice? _mute(Words words) {
    if (ffi.connType != ConnType.defaultConn ||
        ffi.ffiModel.permissions['audio'] == false ||
        bind.mainGetBuildinOption(key: kOptionHideToolbarDisplaySettings) ==
            'Y') {
      return null;
    }
    const option = 'disable-audio';
    return BarChoice(
      key: 'mute',
      label: words.muteSound,
      selected: bind.sessionGetToggleOptionSync(
          sessionId: ffi.sessionId, arg: option),
      onTap: () =>
          bind.sessionToggleOption(sessionId: ffi.sessionId, value: option),
    );
  }

  /// "Swap control-command key" of the keyboard menu: between a Mac and another computer.
  BarChoice? _swap(Words words) {
    if (ffi.connType != ConnType.defaultConn ||
        bind.mainGetBuildinOption(key: kOptionHideToolbarKeyboardSettings) ==
            'Y') {
      return null;
    }
    final entry = toolbarKeyboardToggles(ffi)
        .where((item) => item.actionId == kShortcutActionToggleSwapCtrlCmd)
        .firstOrNull;
    final onChanged = entry?.onChanged;
    return entry == null || onChanged == null
        ? null
        : BarChoice(
            key: 'swap-keys',
            label: words.swapKeys,
            selected: entry.value,
            onTap: () => onChanged(!entry.value),
          );
  }

  List<BarChoice> _more(BuildContext context, Words words) {
    final menu = toolbarControls(context, id, ffi);
    final full = stateGlobal.fullscreen.value;
    BarChoice? of(String name, String key, String label) {
      final onPressed = menu
          .where((item) => item.name == name || item.actionId == name)
          .firstOrNull
          ?.onPressed;
      return onPressed == null
          ? null
          : BarChoice(key: key, label: label, onTap: onPressed);
    }

    final restart = of(kShortcutActionRestartRemote, 'restart', '');
    final paste =
        of(kShortcutActionSendClipboardKeystrokes, 'paste', words.pasteTyping);
    return [
      BarChoice(
        key: 'fullscreen',
        label: full ? words.leaveFullScreen : words.fullScreen,
        onTap: () => stateGlobal.setFullscreen(!full),
      ),
      if (_watch(words) case final watch?) watch,
      ...[
        _mute(words),
        _swap(words),
        of(kShortcutActionSendCtrlAltDel, 'ctrl-alt-del', words.ctrlAltDel),
        of('elevate', 'elevate', words.askAdmin),
        // Nothing can be typed while only watching.
        ffi.ffiModel.viewOnly ? null : paste,
        of(kShortcutActionRefresh, 'refresh', words.refresh),
      ].nonNulls,
      // Its own question, in our words: upstream's stays for the other ways to restart.
      if (restart != null)
        BarChoice(
          key: 'restart',
          label: words.restartTheirs,
          question: words.restartAsk,
          yes: words.restart,
          onTap: () =>
              bind.sessionRestartRemoteDevice(sessionId: ffi.sessionId),
        ),
    ];
  }
}
