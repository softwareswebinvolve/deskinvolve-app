import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/formatter/id_formatter.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/state_model.dart';
import 'package:get/get.dart';
import 'package:window_manager/window_manager.dart';

import 'app.dart';
import 'look.dart';
import 'mac_permissions.dart';
import 'open_lease.dart';
import 'support_view.dart';
import 'words.dart';

/// Connects [SupportHomeView] to the core.
class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> with WindowListener {
  late final Timer _timer;
  final _lease = OpenLease(
    (said) => bind.mainSetCommon(key: 'app-window-open', value: said),
  );
  var _help = Help.idle;
  var _reach = Reach.starting;
  var _permissions = const <MacPermission, bool>{};
  var _permanent = Permanent.checking;
  final _open = Stopwatch()..start();
  var _reading = false;
  var _sessions = 0;

  /// Runs while there is no password and nobody is connected.
  final _without = Stopwatch();
  var _noPassword = NoPassword.notYet;
  BuildContext? _permanentOpen;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    watchHoldUps();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _read());
    onMainWindowHidden = _lease.hidden;
    _lease.open();
    _read();
  }

  @override
  void dispose() {
    if (onMainWindowHidden == _lease.hidden) onMainWindowHidden = null;
    // First, as in [onWindowClose].
    _lease.dispose();
    windowManager.removeListener(this);
    _timer.cancel();
    super.dispose();
  }

  /// Closing the app keeps everyone out (`reachable` in `src/policy.rs`). Permanent access is the
  /// exception, and every screen says when it is on.
  /// Quitting or killing it does the same without this.
  @override
  void onWindowClose() {
    _lease.closing();
    _cancelHelp();
    closeDialogs(context);
  }

  /// The window can come back without a new start, by a click on the Dock icon.
  @override
  void onWindowFocus() => _lease.focused(windowManager.isVisible);

  Future<void> _cancelHelp() async {
    await bind.mainSetCommon(key: 'help-request-cancel', value: '');
    await _read();
  }

  Future<void> _read() async {
    if (_reading) return;
    _reading = true;
    try {
      final sessions = await readConnectStatus();
      final help = await bind.mainGetCommon(key: 'help-request-state');
      final permanent = await bind.mainGetCommon(
        key: 'permanent-access',
      );
      final paused = await mainGetBoolOption(kOptionStopService);
      final permissions = readMacPermissions(support: true);
      final reach = supportReach(
        paused: paused,
        permissions: permissions.values,
        service: stateGlobal.svcStatus.value,
      );
      final oldApp = await whatIsInTheWay(
        sessions: sessions,
        password: _password,
        help: help,
      );
      if (!mounted) return;
      if (sessions > 0 && _permanentOpen != null) {
        // Whoever has just connected must not see the password or press the buttons.
        Navigator.of(_permanentOpen!).pop();
      }
      _sessions = sessions;
      final none =
          reach == Reach.ready && sessions == 0 && _shownPassword.isEmpty;
      none ? _without.start() : (_without..stop()).reset();
      final givesHelp =
          none && await bind.mainGetCommon(key: 'gives-help') == 'true';
      if (!mounted) return;
      setState(() {
        _noPassword = noPasswordReason(
          sessions: sessions,
          without: _without.elapsed,
          givesHelp: givesHelp,
          oldApp: oldApp,
        );
        _help = Help.values.firstWhere(
          (h) => h.name == help,
          orElse: () => Help.idle,
        );
        _permanent = permanentAfter(permanent, _open.elapsed);
        _reach = reach;
        _permissions = permissions;
      });
    } catch (e) {
      debugPrint('Cannot read the state of the app: $e');
    } finally {
      _reading = false;
    }
  }

  /// While someone is connected it is hidden, and changed afterwards.
  String get _shownPassword => _sessions > 0 ? '' : _password;

  String get _password {
    final password = gFFI.serverModel.serverPasswd.text;
    return password == '-' ? '' : password;
  }

  void _copy(String text) => Clipboard.setData(ClipboardData(text: text));

  void _fix() {
    if (_reach == Reach.paused) {
      start_service(true);
    } else if (_reach == Reach.needsPermission) {
      showMacPermissions(context, support: true);
    }
  }

  Future<void> _showPermanent() async {
    final connected = _sessions > 0;
    final installed = bind.mainIsInstalled();
    await showOurDialog(context, currentWords(), clickOutsideCloses: false, (
      context,
    ) {
      if (!connected) _permanentOpen = context;
      return PermanentAccessView(
        connected: connected,
        onMac: isMacOS && !installed,
        state: _permanent,
        needsInstall: !installed ||
            (isMacOS && !bind.mainIsInstalledDaemon(prompt: false)),
        pressedHere: pressedHere,
        mayTurnOff: () => mayTurnOff(connected: _sessions > 0),
        makePassword: () => bind.mainGetCommon(key: 'new-permanent-password'),
        turnOff: () => bind.mainSetPermanentPasswordWithResult(password: ''),
        onInstall: () {
          Navigator.of(context).pop();
          if (isWindows) {
            bind.mainGotoInstall();
          } else {
            bind.mainIsInstalledDaemon(prompt: true);
          }
        },
        onCopy: _copy,
        onClose: () => Navigator.of(context).pop(),
      );
    });
    _permanentOpen = null;
  }

  @override
  Widget build(BuildContext context) {
    // Of the frame around this screen, so that a new language shows at once.
    Words.of(context);
    return AnimatedBuilder(
      animation: gFFI.serverModel,
      builder: (_, __) {
        final id = (gFFI.serverModel.serverId as IDTextEditingController).id;
        return Obx(
          () => SupportHomeView(
            id: RegExp(r'^[0-9]+$').hasMatch(id) ? id : '',
            password: _shownPassword,
            pressedHere: pressedHere,
            help: _help,
            reach: _reach,
            permissions: _permissions,
            noPassword: _noPassword,
            permanent: _permanent,
            updateReady: stateGlobal.updateUrl.value.isNotEmpty,
            onHelp: (name) async {
              setState(() => _help = Help.sending);
              await bind.mainSetCommon(
                key: 'help-request-start',
                value: name,
              );
            },
            onCancelHelp: _cancelHelp,
            onNewPassword: () => bind.mainUpdateTemporaryPassword(),
            onCopy: _copy,
            onFix: _fix,
            onPermanent: _showPermanent,
            onAbout: () => showAbout(context),
            onUpdate: () => openUrl(stateGlobal.updateUrl.value),
          ),
        );
      },
    );
  }
}

/// The core's answer to `old-app`, looked for only while there is no password. Ends a waiting [help]
/// request that is over.
Future<String> whatIsInTheWay({
  required int sessions,
  required String password,
  required String help,
}) async {
  // Without "Get help" the server may not be reached either, so this does not wait for it.
  final oldApp = sessions == 0 && password.isEmpty
      ? await bind.mainGetCommon(key: 'old-app')
      : 'no';
  if ((sessions > 0 || oldAppFound(oldApp)) && help != Help.idle.name) {
    // They are in, so it has done its work. Or nobody can come because of the old app, and the
    // button to cancel it is gone. A search that failed can work a second later.
    bind.mainSetCommon(key: 'help-request-cancel', value: '');
  }
  return oldApp;
}

/// The first thing that has to be solved comes first.
Reach supportReach({
  required bool paused,
  required Iterable<bool> permissions,
  required SvcStatus service,
}) {
  if (service == SvcStatus.unreadable) return Reach.unreadable;
  if (paused) return Reach.paused;
  if (permissions.contains(false)) return Reach.needsPermission;
  switch (service) {
    case SvcStatus.ready:
      return Reach.ready;
    case SvcStatus.connecting:
      return Reach.starting;
    case SvcStatus.notReady:
      return Reach.noServer;
    case SvcStatus.unreadable:
      return Reach.unreadable;
  }
}
