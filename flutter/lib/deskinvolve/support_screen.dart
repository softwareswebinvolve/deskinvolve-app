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
import 'open_lease.dart';
import 'support_view.dart';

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
  var _permanent = Permanent.checking;
  final _open = Stopwatch()..start();
  var _reading = false;
  var _sessions = 0;
  BuildContext? _permanentOpen;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    watchHoldUps();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _read());
    _lease.open();
    _read();
  }

  @override
  void dispose() {
    // First, as in [onWindowClose].
    _lease.close();
    windowManager.removeListener(this);
    _timer.cancel();
    super.dispose();
  }

  /// Closing the app keeps everyone out, because the scam warning says so (`reachable` in
  /// `src/policy.rs`; permanent access is the exception, and the warning says that instead).
  /// Quitting or killing it does the same without this.
  @override
  void onWindowClose() {
    // First, so that nothing that goes wrong below leaves the door open.
    _lease.close();
    _cancelHelp();
    closeDialogs(context);
  }

  /// The window can come back without a new start, by a click on the Dock icon.
  @override
  void onWindowFocus() async {
    // A late event of a window that has just been closed does not open it again.
    if (await windowManager.isVisible() && mounted) _lease.open();
  }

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
      final reach = supportReach(
        paused: paused,
        permissions: readMacPermissions(support: true).values,
        service: stateGlobal.svcStatus.value,
      );
      if (sessions > 0 && help != Help.idle.name) {
        // They are in: the request has done its work.
        bind.mainSetCommon(key: 'help-request-cancel', value: '');
      }
      if (!mounted) return;
      if (sessions > 0 && _permanentOpen != null) {
        // Whoever has just connected must not see the password or press the buttons.
        Navigator.of(_permanentOpen!).pop();
      }
      _sessions = sessions;
      setState(() {
        _help = Help.values.firstWhere(
          (h) => h.name == help,
          orElse: () => Help.idle,
        );
        _permanent = permanentAfter(permanent, _open.elapsed);
        _reach = reach;
      });
    } catch (e) {
      debugPrint('Cannot read the state of the app: $e');
    } finally {
      _reading = false;
    }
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
    if (_sessions > 0) {
      // The core refuses it as well (`src/ipc.rs`).
      await showOurDialog(
        context,
        currentWords(),
        (context) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(currentWords().permanentBusy),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(currentWords().close),
            ),
          ],
        ),
      );
      return;
    }
    final installed = bind.mainIsInstalled();
    await showOurDialog(context, currentWords(), clickOutsideCloses: false, (
      context,
    ) {
      _permanentOpen = context;
      return PermanentAccessView(
        onMac: isMacOS && !installed,
        state: _permanent,
        needsInstall: !installed ||
            (isMacOS && !bind.mainIsInstalledDaemon(prompt: false)),
        pressedHere: pressedHere,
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
    final words = currentWords();
    return OurScreen(
      words: words,
      child: AnimatedBuilder(
        animation: gFFI.serverModel,
        builder: (_, __) {
          final password = gFFI.serverModel.serverPasswd.text;
          final id = (gFFI.serverModel.serverId as IDTextEditingController).id;
          return Obx(
            () => SupportHomeView(
              id: RegExp(r'^[0-9]+$').hasMatch(id) ? id : '',
              // While someone is connected it is hidden, and changed afterwards.
              password: password == '-' || _sessions > 0 ? '' : password,
              pressedHere: pressedHere,
              help: _help,
              reach: _reach,
              hindi: words.hindi,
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
              onLanguage: (hindi) async {
                await chooseLanguage(hindi);
                if (mounted) setState(() {});
              },
              onFix: _fix,
              onPermanent: _showPermanent,
              onAbout: () => showAbout(context),
              onUpdate: () => openUrl(stateGlobal.updateUrl.value),
            ),
          );
        },
      ),
    );
  }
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
