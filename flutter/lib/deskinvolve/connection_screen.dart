import 'dart:async';
import 'dart:math' show max;

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/desktop/pages/server_page.dart';
import 'package:flutter_hbb/desktop/widgets/windows_cm_window_position.dart';
import 'package:flutter_hbb/main.dart' show sayCmWindowIsThere;
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/server_model.dart';
import 'package:get/get.dart';
import 'package:window_manager/window_manager.dart';

import 'app.dart';
import 'connection_view.dart';
import 'look.dart';
import 'window.dart';

/// Whether the details (permissions, chat) are open below the bar.
final connectionDetailsOpen = false.obs;

/// What this window has to show for the current connections.
class Connections {
  Connections(List<Client> clients)
      : waiting =
            clients.where((c) => !c.authorized && !c.disconnected).firstOrNull,
        connected =
            clients.where((c) => c.authorized && !c.disconnected).toList(),
        left = clients.where((c) => c.disconnected).toList();

  /// The first one still asking.
  final Client? waiting;
  final List<Client> connected;
  final List<Client> left;

  static String kind(Client client) {
    switch (client.type_()) {
      case ClientType.file:
        return 'file';
      case ClientType.camera:
        return 'camera';
      case ClientType.terminal:
        return 'terminal';
      case ClientType.portForward:
        return 'port';
      case ClientType.remote:
        return 'screen';
    }
  }

  /// One staff member often has a screen and a file session at once.
  String get names => (connected.isEmpty ? left : connected)
      .map((c) => c.name)
      .where((name) => name.isNotEmpty)
      .toSet()
      .join(', ');
}

/// The window beside the session: first the question, then the bar that stays.
class ConnectionScreen extends StatefulWidget {
  const ConnectionScreen({super.key, required this.clients});

  final List<Client> clients;

  @override
  State<ConnectionScreen> createState() => _ConnectionScreenState();
}

class _ConnectionScreenState extends State<ConnectionScreen>
    with WindowListener {
  Size? _size;

  /// Whom Disconnect was pressed for.
  final _ending = <int>{};
  late final Timer _screens;
  late final Timer _signs;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    watchHoldUps();
    _signs = Timer.periodic(
      const Duration(seconds: 1),
      (_) => sayCmWindowIsThere(),
    );
    // A screen that is unplugged or changed does not count as a move.
    _screens = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _keepInView(),
    );
  }

  @override
  void dispose() {
    _screens.cancel();
    _signs.cancel();
    windowManager.removeListener(this);
    super.dispose();
  }

  /// Dragging the bar off the screen would hide the session and the Disconnect button.
  @override
  void onWindowMoved() => _keepInView();

  Future<void> _keepInView() async {
    final screens = await freeAreas();
    final window = await windowManager.getBounds();
    final visible = insideAScreen(window, screens);
    if (visible != window.topLeft) await windowManager.setPosition(visible);
  }

  /// Chat is upstream's page and sets its own, wider size.
  void _fitWindow(Connections state) {
    if (gFFI.chatModel.isShowCMSidePage) {
      _size = null;
      return;
    }
    final full = state.waiting != null ||
        connectionDetailsOpen.value ||
        widget.clients.isEmpty;
    final wanted = state.waiting != null && state.connected.isNotEmpty
        ? Size(
            kConnectionManagerWindowSizeClosedChat.width,
            kConnectionManagerWindowSizeClosedChat.height + ConnectedBar.height,
          )
        : full
            ? kConnectionManagerWindowSizeClosedChat
            : Size(
                kConnectionManagerWindowSizeClosedChat.width,
                ConnectedBar.height + 4,
              );
    if (wanted == _size) return;
    _size = wanted;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final window = await windowManager.getBounds();
      final size = fitted(window, wanted, await freeAreas()).size;
      if (isWindows) {
        await setWindowsCmWindowBounds(size);
      } else {
        await windowManager.setSizeAlignment(size, Alignment.topRight);
      }
    });
  }

  Future<void> _toggleDetails() async {
    if (connectionDetailsOpen.value && gFFI.chatModel.isShowCMSidePage) {
      await gFFI.chatModel.toggleCMSidePage();
    }
    connectionDetailsOpen.toggle();
  }

  Future<void> _closeLeft(List<Client> left) async {
    for (final client in left) {
      await bind.cmRemoveDisconnectedConnection(connId: client.id);
    }
    if (await bind.cmGetClientsLength() == 0) windowManager.close();
  }

  @override
  Widget build(BuildContext context) {
    final state = Connections(widget.clients);
    final waiting = state.waiting;
    return Obx(() {
      final open = connectionDetailsOpen.value;
      _fitWindow(state);
      return OurScreen(
        words: currentWords(),
        child: Stack(
          children: [
            Column(
              children: [
                ConnectedBar(
                  names: state.names,
                  connected: state.connected.isNotEmpty,
                  ending: state.connected.every((c) => _ending.contains(c.id)),
                  open: open,
                  onDisconnect: () {
                    if (state.connected.isEmpty) {
                      _closeLeft(state.left);
                    } else {
                      setState(() =>
                          _ending.addAll(state.connected.map((c) => c.id)));
                      for (final client in state.connected) {
                        bind.cmCloseConnection(connId: client.id);
                      }
                    }
                  },
                  onDetails: _toggleDetails,
                  onDrag: () => windowManager.startDragging(),
                ),
                // Always there, because it also follows the list of connections. When the window
                // is only as high as the bar, it is cut off.
                Expanded(
                  child: ClipRect(
                    child: LayoutBuilder(
                      builder: (context, size) {
                        final height = max(
                          size.maxHeight,
                          kConnectionManagerWindowSizeClosedChat.height -
                              ConnectedBar.height -
                              4,
                        );
                        return OverflowBox(
                          alignment: Alignment.topCenter,
                          minHeight: height,
                          maxHeight: height,
                          child: ExcludeSemantics(
                            excluding: !open,
                            child: Theme(
                              data: MyTheme.lightTheme,
                              child: ConnectionManager(),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
            if (waiting != null)
              Positioned.fill(
                // While someone is connected, their bar and Disconnect stay on top.
                top: state.connected.isEmpty ? 0 : ConnectedBar.height,
                child: Material(
                  color: Colors.white,
                  child: AcceptView(
                    key: ValueKey(waiting.id),
                    name: waiting.name,
                    id: waiting.peerId,
                    kind: Connections.kind(waiting),
                    showLogo: state.connected.isEmpty,
                    // A click made through a running session does not count.
                    onAccept: () async {
                      if (!await acceptedHere(waiting.id)) return false;
                      gFFI.serverModel.sendLoginResponse(waiting, true);
                      return true;
                    },
                    refused: (words) => pressRefused(words, accept: true),
                    onReject: () => bind.cmCloseConnection(connId: waiting.id),
                  ),
                ),
              ),
          ],
        ),
      );
    });
  }
}
