import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/models/peer_model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/state_model.dart';
import 'package:get/get.dart';
import 'package:window_manager/window_manager.dart';

import 'app.dart';
import 'home.dart' show Side, openSide;
import 'links.dart';
import 'look.dart';
import 'mac_permissions.dart';
import 'quality.dart';
import 'team_view.dart';
import 'words.dart';

/// Shown to the customer when connecting (`src/client.rs`).
const _staffName = 'staff-name';

/// Connects [TeamHomeView] to the core.
class TeamScreen extends StatefulWidget {
  const TeamScreen({super.key});

  @override
  State<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends State<TeamScreen> with WindowListener {
  late final Timer _timer;
  var _allowed = <MacPermission, bool>{};
  var _starting = false;

  /// As the core says it, or empty.
  var _refusal = '';

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    bind.mainLoadRecentPeers();
    _timer = Timer.periodic(const Duration(seconds: 8), (_) => _read());
    Future.delayed(const Duration(seconds: 1), _read);
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    _timer.cancel();
    super.dispose();
  }

  @override
  void onWindowFocus() {
    bind.mainLoadRecentPeers();
    _read();
  }

  @override
  void onWindowClose() {
    closeDialogs(context);
    bind.mainOnMainWindowClose();
  }

  Future<void> _read() async {
    if (!mounted) return;
    setState(() => _allowed = readMacPermissions(support: false));
    final ids = _recent().map((c) => c.id).toList();
    if (ids.isNotEmpty && !await windowManager.isMinimized()) {
      await bind.queryOnlines(ids: ids);
    }
  }

  /// Asks first, so that the answer stands beside the button and not in another window. The core
  /// asks again before every connection (`src/give_help.rs`), so this is no guard.
  Future<void> _go(Future<void> Function() connect) async {
    setState(() => _refusal = '');
    var refusal = '';
    try {
      refusal = await whyNotGiveHelp(
        () => bind.mainGetCommon(key: 'why-not-give-help'),
        onStarting: () {
          if (mounted) setState(() => _starting = true);
        },
      );
    } finally {
      if (mounted) {
        setState(() {
          _starting = false;
          _refusal = refusal;
        });
      }
    }
    if (mounted && refusal.isEmpty) await connect();
  }

  List<RecentComputer> _recent() => gFFI.recentPeersModel.peers
      .where((peer) => typedComputerId(peer.id) != null)
      .map(
        (peer) =>
            RecentComputer(id: peer.id, name: _name(peer), online: peer.online),
      )
      .toList();

  static String _name(Peer peer) => [
        peer.alias,
        peer.hostname,
        peer.username,
      ].firstWhere((name) => name.trim().isNotEmpty, orElse: () => '');

  Future<void> _remove(RecentComputer computer) async {
    final yes = await showOurDialog<bool>(
      context,
      currentWords(),
      (context) => RemoveView(
        name: computer.name.isEmpty ? Look.grouped(computer.id) : computer.name,
        onAnswer: (yes) => Navigator.of(context).pop(yes),
      ),
    );
    if (yes != true) return;
    await bind.mainRemovePeer(id: computer.id);
    await bind.mainLoadRecentPeers();
  }

  @override
  Widget build(BuildContext context) {
    // Of the frame around this screen, so that a new language shows at once.
    final words = Words.of(context);
    return AnimatedBuilder(
      animation: gFFI.recentPeersModel,
      builder: (_, __) => Obx(
        () => TeamHomeView(
          recent: _recent(),
          quality: Quality.fromImageQuality(
            bind.mainGetUserDefaultOption(key: 'image_quality'),
          ),
          staffName: bind.mainGetLocalOption(key: _staffName),
          starting: _starting,
          refusal:
              _refusal.isEmpty ? null : words.session(_refusal) ?? words.failed,
          updateReady: stateGlobal.updateUrl.value.isNotEmpty,
          needsPermission: _allowed.values.contains(false),
          onConnect: (id) => _go(() async => connect(context, id)),
          onPassword: (id) => _go(() async {
            await askPasswordFirst();
            if (mounted) await connect(context, id);
          }),
          onFiles: (id) =>
              _go(() async => connect(context, id, isFileTransfer: true)),
          onRemove: _remove,
          nameAllowed: nameAllowed,
          onQuality: (quality) async {
            for (final option in quality.options.entries) {
              await bind.mainSetUserDefaultOption(
                key: option.key,
                value: option.value,
              );
            }
            if (mounted) setState(() {});
          },
          onStaffName: (name) =>
              bind.mainSetLocalOption(key: _staffName, value: name),
          onFixPermission: () => showMacPermissions(context, support: false),
          onAbout: () => showAbout(context),
          onUpdate: () => openUrl(stateGlobal.updateUrl.value),
        ),
      ),
    );
  }
}

/// Empty when this computer may connect now. While the app still starts, asks again for as long as
/// that can take.
Future<String> whyNotGiveHelp(
  Future<String> Function() ask, {
  required void Function() onStarting,
  Duration every = const Duration(milliseconds: 500),
}) async {
  for (var left = 20;; left--) {
    final refusal = await ask();
    if (left == 0 || !Words.stillStarting(refusal)) return refusal;
    onStarting();
    await Future.delayed(every);
  }
}

/// The same rule the other computer applies (`src/policy.rs`).
bool nameAllowed(String name) =>
    bind.mainGetCommonSync(key: 'name-allowed:$name') == 'true';

var _asking = false;

/// While somebody can come in or is in, a link could be theirs.
bool linksWelcome(Side side, int sessions) =>
    side != Side.getHelp && sessions == 0;

/// For links: nothing happens until the person using this app chooses how to connect. A
/// password never comes from the link; it is typed in the session window. [toFront] brings the
/// window up when there is something to ask.
Future<void> askToConnect(
  String id, {
  required Future<void> Function() toFront,
}) async {
  if (_asking) return;
  _asking = true;
  try {
    final sessions = stateGlobal.videoConnCount;
    Future<bool> welcome() async =>
        linksWelcome(openSide.value, await readConnectStatus());
    if (!await welcome()) return;
    await toFront();
    final context = globalKey.currentContext;
    if (context == null || !context.mounted) return;
    final answer = await showOurDialogUntil<LinkAnswer>(
      context,
      currentWords(),
      (context) => AskToConnectView(
        id: id,
        name: bind.mainGetLocalOption(key: _staffName),
        nameAllowed: nameAllowed,
        onAnswer: (answer, name) async {
          if (answer != LinkAnswer.cancel) {
            await bind.mainSetLocalOption(key: _staffName, value: name);
          }
          if (context.mounted) Navigator.of(context).pop(answer);
        },
      ),
      sessions: sessions,
      over: (count) => count > 0,
    );
    if (answer == null || answer == LinkAnswer.cancel) return;
    if (!await welcome() || !context.mounted) return;
    if (answer == LinkAnswer.askThem) {
      await connect(context, id, loginMethod: 'request-approval');
    } else if (answer == LinkAnswer.password) {
      await askPasswordFirst();
      if (context.mounted) await connect(context, id);
    }
  } finally {
    _asking = false;
  }
}
