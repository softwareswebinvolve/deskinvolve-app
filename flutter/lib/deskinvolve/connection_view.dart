import 'package:flutter/material.dart';

import 'look.dart';
import 'words.dart';

/// Asks the person at this computer. Nothing is shared before Accept.
class AcceptView extends StatelessWidget {
  const AcceptView({
    super.key,
    required this.name,
    required this.id,
    required this.kind,
    required this.onAccept,
    required this.onReject,
  });

  /// As given by the connecting app. It is not proof of who they are.
  final String name;
  final String id;

  /// 'screen', 'file', 'camera', 'terminal' or 'port'
  final String kind;
  final VoidCallback onAccept;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final words = Words.of(context);
    return LayoutBuilder(
      builder: (context, size) => SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: size.maxHeight - 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Logo(height: 30, under: 'Support'),
                  ),
                  const SizedBox(height: 14),
                  Text(words.wantsToConnect, style: Look.title),
                  const SizedBox(height: 10),
                  Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(words.person, style: Look.small),
                        Text(
                          name.isEmpty ? '—' : name,
                          key: const Key('who'),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Look.title,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${words.theirId}: ${Look.grouped(id)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Look.small,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(words.wants(kind)),
                  const SizedBox(height: 10),
                  Panel(
                    color: Look.amberTint,
                    child: Text(
                      words.acceptOnly,
                      style: Look.body.copyWith(
                        fontWeight: FontWeight.w600,
                        color: Look.amberText,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('reject'),
                      onPressed: onReject,
                      child: Text(words.reject),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      key: const Key('accept'),
                      style: ButtonStyle(
                        padding: WidgetStateProperty.all(
                          const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                      onPressed: onAccept,
                      child: Text(words.accept, maxLines: 1),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// On screen for the whole session. It has no way to hide it.
class ConnectedBar extends StatelessWidget {
  const ConnectedBar({
    super.key,
    required this.names,
    required this.connected,
    required this.open,
    required this.onDisconnect,
    required this.onDetails,
    required this.onDrag,
  });

  static const height = 96.0;

  final String names;

  /// False once they have left; the button then closes the window.
  final bool connected;

  /// Whether the details below the bar are shown.
  final bool open;
  final VoidCallback onDisconnect;
  final VoidCallback onDetails;
  final VoidCallback onDrag;

  @override
  Widget build(BuildContext context) {
    final words = Words.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanStart: (_) => onDrag(),
      child: SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 6, 8),
          child: Column(
            children: [
              Row(
                children: [
                  Dot(connected ? Look.green : Look.muted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      connected ? words.connected : words.hasLeft,
                      key: const Key('connected'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Look.title.copyWith(fontSize: 15),
                    ),
                  ),
                  IconButton(
                    key: const Key('details'),
                    tooltip: words.details,
                    color: Look.text,
                    constraints: const BoxConstraints.tightFor(
                      width: 36,
                      height: 36,
                    ),
                    padding: EdgeInsets.zero,
                    onPressed: onDetails,
                    icon: Icon(open ? Icons.expand_less : Icons.expand_more),
                  ),
                ],
              ),
              const Spacer(),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      names,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Look.small,
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    key: const Key('disconnect'),
                    style: ButtonStyle(
                      backgroundColor: WidgetStateProperty.all(
                        connected ? Look.red : Look.blue,
                      ),
                      padding: WidgetStateProperty.all(
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                      ),
                    ),
                    onPressed: onDisconnect,
                    child: Text(connected ? words.disconnect : words.close),
                  ),
                  const SizedBox(width: 6),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
