import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'look.dart';
import 'words.dart';

/// Asks the person at this computer. Nothing is shared before Accept.
class AcceptView extends StatefulWidget {
  const AcceptView({
    super.key,
    required this.name,
    required this.id,
    required this.kind,
    this.showLogo = true,
    required this.onAccept,
    this.refused = _pressAgain,
    required this.onReject,
  });

  /// As given by the connecting app. It is not proof of who they are.
  final String name;
  final String id;

  /// 'screen', 'file', 'camera', 'terminal' or 'port'
  final String kind;

  /// Not when the bar is above it.
  final bool showLogo;

  /// False when it did not count, for example because a caller made the click.
  final Future<bool> Function() onAccept;

  /// What to say then.
  final String Function(Words words) refused;
  final VoidCallback onReject;

  @override
  State<AcceptView> createState() => _AcceptViewState();
}

String _pressAgain(Words words) => words.acceptAgain;

class _AcceptViewState extends State<AcceptView> {
  final _keys = FocusNode();
  bool _checking = false;
  bool _again = false;

  Future<void> _accept() async {
    setState(() {
      _checking = true;
      _again = false;
    });
    var accepted = false;
    try {
      accepted = await widget.onAccept();
    } finally {
      if (mounted) {
        setState(() {
          _checking = false;
          _again = !accepted;
        });
      }
    }
  }

  @override
  void initState() {
    super.initState();
    // Esc rejects. No key accepts: neither button has the focus.
    WidgetsBinding.instance.addPostFrameCallback((_) => _keys.requestFocus());
  }

  @override
  void dispose() {
    _keys.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final words = Words.of(context);
    // Both answers stay in place; only the text above them may scroll.
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): widget.onReject,
      },
      child: Focus(
        focusNode: _keys,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.showLogo) ...const [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Logo(height: 30, under: 'Support'),
                        ),
                        SizedBox(height: 12),
                      ],
                      Text(words.wantsTo(widget.kind), style: Look.title),
                      const SizedBox(height: 10),
                      Panel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(words.person, style: Look.label),
                            Text(
                              widget.name.isEmpty ? words.noName : widget.name,
                              key: const Key('who'),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Look.title,
                            ),
                            const SizedBox(height: 4),
                            Text(words.theirId, style: Look.label),
                            Text(
                              Look.grouped(widget.id),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Look.body.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(words.wants(widget.kind)),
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
                      const SizedBox(height: 10),
                    ],
                  ),
                ),
              ),
              if (_again)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    widget.refused(words),
                    key: const Key('accept-again'),
                    style: Look.body.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('reject'),
                      onPressed: widget.onReject,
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
                      onPressed: _checking ? null : _accept,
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
    final line = Look.small.copyWith(height: 1.25);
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
                    // Two lines, so that a long name never pushes the warning out.
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          names.isEmpty ? words.noName : names,
                          key: const Key('names'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: line.copyWith(color: Look.text),
                        ),
                        if (names.isNotEmpty)
                          Text(
                            words.nameNotChecked,
                            key: const Key('not-checked'),
                            maxLines: 1,
                            style: line,
                          ),
                      ],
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
