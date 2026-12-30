import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'look.dart';
import 'words.dart';

/// The one bar over the other person's screen, for the person who helps.

enum PeerState { good, slow, reconnecting }

/// The other person's connection: one word, and the numbers behind it for whoever points at it.
@immutable
class PeerStatus {
  const PeerStatus(this.state, [this.details = '']);

  final PeerState state;
  final String details;

  @override
  bool operator ==(Object other) =>
      other is PeerStatus && other.state == state && other.details == details;

  @override
  int get hashCode => Object.hash(state, details);
}

/// One row, or one screen, of what opens under a button.
class BarChoice {
  const BarChoice({
    required this.key,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.question,
    this.yes,
  });

  final String key;
  final String label;
  final VoidCallback onTap;
  final bool selected;

  /// Asked once before [onTap]; [yes] is the button that then does it.
  final String? question;
  final String? yes;
}

/// Whether the bar is shrunk to its tab. Lives as long as the session's page, because the bar
/// itself is built anew when the page changes around it.
class SessionBarMemory {
  static const openFor = Duration(minutes: 1);

  final shrunk = ValueNotifier(false);
  Timer? _timer;
  var _started = false;

  void start({bool shrunk = false}) {
    if (_started) return;
    _started = true;
    this.shrunk.value = shrunk;
    if (!shrunk) _count();
  }

  /// Open for another [openFor].
  void open() {
    shrunk.value = false;
    _count();
  }

  void _count() {
    _timer?.cancel();
    _timer = Timer(openFor, () => shrunk.value = true);
  }

  void dispose() => _timer?.cancel();
}

enum _Panel { screens, picture, more }

const _labelStyle = TextStyle(
  fontFamily: Look.font,
  fontFamilyFallback: Look.fallback,
  fontSize: 13,
  height: 1.25,
  fontWeight: FontWeight.w600,
);
const _nameStyle = TextStyle(
  fontFamily: Look.font,
  fontFamilyFallback: Look.fallback,
  fontSize: 13,
  height: 1.25,
  fontWeight: FontWeight.w700,
  color: Look.heading,
);
const _iconSize = 18.0;
const _iconButton = 36.0;

/// An entry that is null is not shown.
class SessionBarView extends StatefulWidget {
  const SessionBarView({
    super.key,
    required this.name,
    required this.status,
    required this.memory,
    required this.onEnd,
    this.startShrunk = false,
    this.pinned = false,
    this.screens,
    this.onFiles,
    this.onChat,
    this.unread = false,
    this.picture,
    this.more,
  });

  final String name;
  final ValueListenable<PeerStatus> status;
  final SessionBarMemory memory;
  final bool startShrunk;

  /// Never shrinks by itself.
  final bool pinned;
  final List<BarChoice>? screens;
  final VoidCallback? onFiles;

  /// Gets the place under the button, for the chat window.
  final void Function(Offset below)? onChat;
  final bool unread;

  /// The choices in groups, read when "Picture" is opened.
  final Future<List<List<BarChoice>>> Function()? picture;
  final List<BarChoice> Function()? more;
  final VoidCallback onEnd;

  @override
  State<SessionBarView> createState() => _SessionBarViewState();
}

class _SessionBarViewState extends State<SessionBarView> {
  final _scope = FocusScopeNode(debugLabel: 'session-bar');
  final _buttons = {for (final panel in _Panel.values) panel: FocusNode()};
  final _firstInPanel = FocusNode();
  final _chatKey = GlobalKey();
  _Panel? _panel;
  String? _asking;
  List<List<BarChoice>> _pictureChoices = const [];
  var _hover = false;

  @override
  void initState() {
    super.initState();
    widget.memory.start(shrunk: widget.startShrunk);
    widget.memory.shrunk.addListener(_changed);
    _scope.addListener(_changed);
  }

  @override
  void dispose() {
    widget.memory.shrunk.removeListener(_changed);
    _scope.removeListener(_changed);
    _scope.dispose();
    for (final node in _buttons.values) {
      node.dispose();
    }
    _firstInPanel.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  var _tab = false;

  /// An open bar stays open while it is in use. A tab opens only when it is pressed.
  bool get _shrinks =>
      widget.memory.shrunk.value &&
      !widget.pinned &&
      (_tab || !(_panel != null || _hover || _scope.hasFocus));

  Future<void> _toggle(_Panel panel) async {
    if (_panel == panel) return _close();
    if (panel == _Panel.picture) {
      final choices = await widget.picture?.call() ?? const [];
      if (!mounted) return;
      _pictureChoices = choices;
    }
    setState(() {
      _panel = panel;
      _asking = null;
    });
    _focusPanel();
  }

  /// For whoever came by keyboard.
  void _focusPanel() {
    if (!_scope.hasFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _panel != null) _firstInPanel.requestFocus();
    });
  }

  void _close() {
    final panel = _panel;
    if (panel == null) return;
    final byKeyboard = _scope.hasFocus;
    setState(() {
      _panel = null;
      _asking = null;
    });
    if (byKeyboard) _buttons[panel]!.requestFocus();
  }

  void _choose(BarChoice choice) {
    if (choice.question != null && _asking != choice.key) {
      setState(() => _asking = choice.key);
      _focusPanel();
      return;
    }
    _close();
    choice.onTap();
  }

  void _openFromTab() {
    final byKeyboard = _scope.hasFocus;
    widget.memory.open();
    setState(() {});
    if (!byKeyboard) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scope.nextFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final words = Words.of(context);
    _tab = _shrinks;
    return LayoutBuilder(
      builder: (context, constraints) => Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.escape): _close,
            },
            child: FocusScope(
              node: _scope,
              child: TapRegion(
                onTapOutside: (_) => _close(),
                child: MouseRegion(
                  onEnter: (_) => setState(() => _hover = true),
                  onExit: (_) => setState(() => _hover = false),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _card(
                        key: Key(_tab ? 'session-tab' : 'session-bar'),
                        child: _tab
                            ? _tabRow(words, constraints.maxWidth - 16)
                            : _row(context, words, constraints.maxWidth - 16),
                      ),
                      if (!_tab) ..._opened(words, constraints.maxHeight),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _card({Key? key, required Widget child, double padding = 5}) =>
      Container(
        key: key,
        padding: EdgeInsets.all(padding),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Look.line),
          boxShadow: const [
            BoxShadow(
              color: Color(0x290E1730),
              blurRadius: 18,
              spreadRadius: -6,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Material(type: MaterialType.transparency, child: child),
      );

  double _textWidth(BuildContext context, String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width.ceilToDouble() + 1;
  }

  static String _stateWord(Words words, PeerState state) => switch (state) {
        PeerState.good => words.linkGood,
        PeerState.slow => words.linkSlow,
        PeerState.reconnecting => words.linkReconnecting,
      };

  Widget _name(Words words) => ValueListenableBuilder<PeerStatus>(
        valueListenable: widget.status,
        builder: (context, status, _) {
          final color =
              status.state == PeerState.good ? Look.green : Look.amberText;
          final block = Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.name,
                  key: const Key('peer-name'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _nameStyle,
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Dot(color),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        _stateWord(words, status.state),
                        key: const Key('peer-state'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _labelStyle.copyWith(
                          color: color,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
          return status.details.isEmpty
              ? block
              : Tooltip(message: status.details, child: block);
        },
      );

  /// What the name and the longest of the three words need, so the bar does not jump.
  double _nameWidth(BuildContext context, Words words) {
    var width = _textWidth(context, widget.name, _nameStyle);
    for (final state in PeerState.values) {
      width = max(
        width,
        14 + _textWidth(context, _stateWord(words, state), _labelStyle),
      );
    }
    return min(width, 170) + 16;
  }

  Widget _row(BuildContext context, Words words, double available) {
    final entries = [
      if (widget.screens != null)
        (_Panel.screens, 'screens', Icons.monitor, words.screens),
      if (widget.onFiles != null)
        (null, 'files', Icons.folder_outlined, words.files),
      if (widget.onChat != null)
        (null, 'chat', Icons.chat_bubble_outline, words.chat),
      if (widget.picture != null)
        (_Panel.picture, 'picture', Icons.image_outlined, words.picture),
      if (widget.more != null)
        (_Panel.more, 'more', Icons.more_horiz, words.more),
    ];
    final wide = [
      for (final entry in entries)
        16 + _iconSize + 6 + _textWidth(context, entry.$4, _labelStyle),
    ];
    final endWidth =
        24 + _iconSize + 6 + _textWidth(context, words.end, _labelStyle);
    final natural = _nameWidth(context, words);
    // Padding and border of the card, and the line after the name.
    const around = 12 + 13.0;
    final inside = available - around - endWidth - 4;
    final showWords =
        natural + wide.fold(0.0, (sum, width) => sum + width) <= inside;
    // Words go before buttons do, and the name gives way before a button is hidden.
    final nameWidth = showWords
        ? natural
        : max(0.0, min(natural, inside - entries.length * _iconButton));
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(width: nameWidth, child: ClipRect(child: _name(words))),
        Container(
          width: 1,
          height: 24,
          margin: const EdgeInsets.symmetric(horizontal: 6),
          color: Look.line,
        ),
        Flexible(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final entry in entries)
                  _button(
                    panel: entry.$1,
                    name: entry.$2,
                    icon: entry.$3,
                    label: entry.$4,
                    showWord: showWords,
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 4),
        _end(words),
      ],
    );
  }

  Widget _button({
    required _Panel? panel,
    required String name,
    required IconData icon,
    required String label,
    required bool showWord,
  }) {
    Widget picture = Icon(icon, size: _iconSize);
    if (name == 'chat' && widget.unread) {
      picture = Stack(
        clipBehavior: Clip.none,
        children: [
          picture,
          const Positioned(
            key: Key('unread'),
            top: -3,
            right: -3,
            child: Dot(Look.blue),
          ),
        ],
      );
    }
    return Tooltip(
      message: label,
      child: TextButton(
        key: Key('bar-$name'),
        focusNode: panel == null ? null : _buttons[panel],
        style: TextButton.styleFrom(
          foregroundColor: Look.heading,
          backgroundColor: panel != null && panel == _panel ? Look.tint : null,
          textStyle: _labelStyle,
          minimumSize: const Size(_iconButton, _iconButton),
          padding: EdgeInsets.symmetric(horizontal: showWord ? 8 : 9),
          visualDensity: VisualDensity.standard,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ).copyWith(side: Look.theme.textButtonTheme.style!.side),
        onPressed: () {
          if (panel != null) {
            _toggle(panel);
            return;
          }
          _close();
          if (name == 'files') {
            widget.onFiles!();
          } else {
            final box =
                _chatKey.currentContext!.findRenderObject() as RenderBox;
            widget.onChat!(box.localToGlobal(Offset(0, box.size.height + 8)));
          }
        },
        child: Row(
          key: name == 'chat' ? _chatKey : null,
          mainAxisSize: MainAxisSize.min,
          children: [
            picture,
            if (showWord) ...[const SizedBox(width: 6), Text(label)],
          ],
        ),
      ),
    );
  }

  Widget _end(Words words) => Tooltip(
        message: words.end,
        child: ElevatedButton(
          key: const Key('bar-end'),
          style: ElevatedButton.styleFrom(
            elevation: 0,
            foregroundColor: Colors.white,
            backgroundColor: Look.red,
            textStyle: _labelStyle,
            minimumSize: const Size(_iconButton, _iconButton),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            visualDensity: VisualDensity.standard,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ).copyWith(side: Look.theme.elevatedButtonTheme.style!.side),
          onPressed: widget.onEnd,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.close, size: _iconSize),
              const SizedBox(width: 6),
              Text(words.end),
            ],
          ),
        ),
      );

  Widget _tabRow(Words words, double available) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Tooltip(
              message: words.showButtons,
              child: TextButton(
                key: const Key('open-bar'),
                style: TextButton.styleFrom(
                  foregroundColor: Look.heading,
                  textStyle: _nameStyle,
                  minimumSize: const Size(_iconButton, _iconButton),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  visualDensity: VisualDensity.standard,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ).copyWith(side: Look.theme.textButtonTheme.style!.side),
                onPressed: _openFromTab,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 190),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          widget.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.expand_more, size: _iconSize),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          _end(words),
        ],
      );

  List<Widget> _opened(Words words, double height) {
    final content = switch (_panel) {
      null => null,
      _Panel.screens => widget.screens == null ? null : _screens(),
      _Panel.picture => widget.picture == null ? null : _pictureRows(),
      _Panel.more => widget.more == null ? null : _moreRows(words),
    };
    if (content == null) return const [];
    return [
      const SizedBox(height: 6),
      ConstrainedBox(
        constraints: BoxConstraints(maxHeight: max(80, height - 76)),
        child: _card(
          key: const Key('session-panel'),
          child: SingleChildScrollView(
            child: SizedBox(width: 250, child: content),
          ),
        ),
      ),
    ];
  }

  Widget _screens() => Wrap(
        alignment: WrapAlignment.center,
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final (i, choice) in widget.screens!.indexed)
            TextButton(
              key: Key(choice.key),
              focusNode: i == 0 ? _firstInPanel : null,
              style: TextButton.styleFrom(
                foregroundColor: choice.selected ? Colors.white : Look.heading,
                backgroundColor: choice.selected ? Look.blue : Look.section,
                textStyle: _labelStyle,
                minimumSize: const Size(44, _iconButton),
                visualDensity: VisualDensity.standard,
              ).copyWith(side: Look.theme.textButtonTheme.style!.side),
              onPressed: () => _choose(choice),
              child: Text(choice.label),
            ),
        ],
      );

  Widget _rowOf(BarChoice choice, {required bool first, bool? ticked}) =>
      TextButton(
        key: Key(choice.key),
        focusNode: first ? _firstInPanel : null,
        style: TextButton.styleFrom(
          foregroundColor: Look.heading,
          textStyle: _labelStyle,
          alignment: Alignment.centerLeft,
          minimumSize: const Size.fromHeight(_iconButton),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          visualDensity: VisualDensity.standard,
        ).copyWith(side: Look.theme.textButtonTheme.style!.side),
        onPressed: () => _choose(choice),
        child: Row(
          children: [
            if (ticked != null) ...[
              Icon(
                Icons.check,
                key: ticked ? Key('${choice.key}-chosen') : null,
                size: _iconSize,
                color: ticked ? Look.blue : Colors.transparent,
              ),
              const SizedBox(width: 8),
            ],
            Expanded(child: Text(choice.label)),
          ],
        ),
      );

  Widget? _pictureRows() {
    if (_pictureChoices.isEmpty) return null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (g, group) in _pictureChoices.indexed) ...[
          if (g > 0) const Divider(height: 9, color: Look.line),
          for (final (i, choice) in group.indexed)
            _rowOf(choice, first: g == 0 && i == 0, ticked: choice.selected),
        ],
      ],
    );
  }

  Widget? _moreRows(Words words) {
    final choices = widget.more!();
    final asked = choices.where((choice) => choice.key == _asking).firstOrNull;
    if (_asking != null && asked != null) {
      return Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(asked.question!, style: _nameStyle),
            const SizedBox(height: 10),
            OutlinedButton(
              key: const Key('ask-no'),
              focusNode: _firstInPanel,
              onPressed: _close,
              child: Text(words.cancel),
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              key: const Key('ask-yes'),
              onPressed: () => _choose(asked),
              child: Text(asked.yes!),
            ),
          ],
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, choice) in choices.indexed)
          _rowOf(choice, first: i == 0),
      ],
    );
  }
}
