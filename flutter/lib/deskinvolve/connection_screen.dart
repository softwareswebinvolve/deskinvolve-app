import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/desktop/pages/server_page.dart';
import 'package:flutter_hbb/desktop/widgets/windows_cm_window_position.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/server_model.dart';
import 'package:get/get.dart';
import 'package:window_manager/window_manager.dart';
import 'package:window_size/window_size.dart' show getScreenList;

import 'app.dart';
import 'connection_view.dart';
import 'look.dart';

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

/// Where a window has to be so that all of it (or its top left part, on a small screen) can be
/// seen: on the screen that shows most of it, or the first one.
Offset insideAScreen(Rect window, List<Rect> screens) {
  if (screens.isEmpty) return window.topLeft;
  double shown(Rect screen) {
    final part = screen.intersect(window);
    return part.width > 0 && part.height > 0 ? part.width * part.height : 0;
  }

  final screen = screens.reduce(
    (best, next) => shown(next) > shown(best) ? next : best,
  );
  return Offset(
    max(screen.left, min(window.left, screen.right - window.width)),
    max(screen.top, min(window.top, screen.bottom - window.height)),
  );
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
  late final Timer _screens;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    // A screen that is unplugged or changed does not count as a move.
    _screens = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _keepInView(),
    );
  }

  @override
  void dispose() {
    _screens.cancel();
    windowManager.removeListener(this);
    super.dispose();
  }

  /// Dragging the bar off the screen would hide the session and the Disconnect button.
  @override
  void onWindowMoved() => _keepInView();

  Future<void> _keepInView() async {
    // Windows reports screens in pixels and windows in scaled units.
    final screens = (await getScreenList())
        .map(
          (s) => isWindows
              ? Rect.fromLTRB(
                  s.visibleFrame.left / s.scaleFactor,
                  s.visibleFrame.top / s.scaleFactor,
                  s.visibleFrame.right / s.scaleFactor,
                  s.visibleFrame.bottom / s.scaleFactor,
                )
              : s.visibleFrame,
        )
        .toList();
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
    final size = state.waiting != null && state.connected.isNotEmpty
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
    if (size == _size) return;
    _size = size;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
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
                  open: open,
                  onDisconnect: () {
                    if (state.connected.isEmpty) {
                      _closeLeft(state.left);
                    } else {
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
                    onAccept: () => checkClickTime(
                      waiting.id,
                      () => gFFI.serverModel.sendLoginResponse(waiting, true),
                    ),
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
