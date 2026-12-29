import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/models/peer_model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/state_model.dart';
import 'package:get/get.dart';
import 'package:window_manager/window_manager.dart';

import 'app.dart';
import 'links.dart';
import 'look.dart';
import 'mac_permissions.dart';
import 'quality.dart';
import 'team_view.dart';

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
    final words = currentWords();
    return OurScreen(
      words: words,
      child: AnimatedBuilder(
        animation: gFFI.recentPeersModel,
        builder: (_, __) => Obx(
          () => TeamHomeView(
            recent: _recent(),
            quality: Quality.fromImageQuality(
              bind.mainGetUserDefaultOption(key: 'image_quality'),
            ),
            staffName: bind.mainGetLocalOption(key: _staffName),
            hindi: words.hindi,
            updateReady: stateGlobal.updateUrl.value.isNotEmpty,
            needsPermission: _allowed.values.contains(false),
            onConnect: (id) => connect(context, id),
            onFiles: (id) => connect(context, id, isFileTransfer: true),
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
            onLanguage: (hindi) async {
              await chooseLanguage(hindi);
              if (mounted) setState(() {});
            },
            onFixPermission: () => showMacPermissions(context, support: false),
            onAbout: () => showAbout(context),
            onUpdate: () => openUrl(stateGlobal.updateUrl.value),
          ),
        ),
      ),
    );
  }
}

/// The same rule the other computer applies (`src/policy.rs`).
bool nameAllowed(String name) =>
    bind.mainGetCommonSync(key: 'name-allowed:$name') == 'true';

var _asking = false;

/// For links: nothing happens until the person using this app chooses how to connect. A
/// password never comes from the link; it is typed in the session window.
Future<void> askToConnect(String id) async {
  final context = globalKey.currentContext;
  if (context == null || _asking) return;
  _asking = true;
  try {
    final answer = await showOurDialog<LinkAnswer>(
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
    );
    if (answer == LinkAnswer.askThem) {
      connect(context, id, loginMethod: 'request-approval');
    } else if (answer == LinkAnswer.password) {
      await askPasswordFirst();
      connect(context, id);
    }
  } finally {
    _asking = false;
  }
}
