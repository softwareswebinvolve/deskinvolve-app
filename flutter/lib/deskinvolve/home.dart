import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'look.dart';
import 'support_view.dart' show Permanent, permanentAfter;
import 'words.dart';

/// What the main window shows. The app always starts with the choice.
enum Side { choice, getHelp, giveHelp }

/// Set by [HomeSides] and by nothing else. A refresh also draws the choice and "Back" in a new
/// language.
final openSide = Side.choice.obs;

/// The choice, and behind it one of the two screens. The other one does not exist meanwhile: nobody
/// can connect to this computer unless the "Get help" screen is there (`OpenLease`).
class HomeSides extends StatefulWidget {
  const HomeSides({
    super.key,
    required this.words,
    required this.getHelp,
    required this.giveHelp,
    required this.permanent,
    required this.sessions,
    required this.onEndSessions,
    required this.onSay,
    required this.onLanguage,
    required this.onAbout,
    this.onBack,
  });

  final Words Function() words;
  final WidgetBuilder getHelp;
  final WidgetBuilder giveHelp;

  /// The core's answer whether permanent access is on.
  final Future<String> Function() permanent;

  /// How many are connected to this computer.
  final RxInt sessions;

  /// Ends them all. Leaving "Get help" alone does not end one with the permanent password.
  final VoidCallback onEndSessions;

  /// Shows a short sentence.
  final ValueChanged<String> onSay;
  final ValueChanged<bool> onLanguage;
  final VoidCallback onAbout;

  /// With the side that is left.
  final void Function(Side side)? onBack;

  @override
  State<HomeSides> createState() => _HomeSidesState();
}

class _HomeSidesState extends State<HomeSides> {
  late final Timer _timer;
  final _open = Stopwatch()..start();
  var _permanent = Permanent.checking;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _read());
    _read();
  }

  @override
  void dispose() {
    _timer.cancel();
    openSide.value = Side.choice;
    super.dispose();
  }

  Future<void> _read() async {
    final answer = await widget.permanent();
    if (!mounted) return;
    final now = permanentAfter(answer, _open.elapsed);
    if (now != _permanent) setState(() => _permanent = now);
  }

  Future<void> _back() async {
    if (_ending) return;
    if (openSide.value == Side.getHelp && widget.sessions.value > 0) {
      if (!await _end() || !mounted) return;
      // First "Get help" goes, and with it the door for the next one (`OpenLease`).
      setState(() => _ending = true);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      widget.onEndSessions();
      final ended = await _ended();
      if (!mounted) return;
      setState(() => _ending = false);
      // Going back would look as if nobody were connected any more.
      if (!ended) return widget.onSay(widget.words().notEnded);
    }
    widget.onBack?.call(openSide.value);
    openSide.value = Side.choice;
  }

  var _ending = false;

  /// Whether they are all gone within five seconds. The count is read every second.
  Future<bool> _ended() async {
    final result = Completer<bool>();
    void end(bool ended) {
      if (!result.isCompleted) result.complete(ended);
    }

    final late = Timer(const Duration(seconds: 5), () => end(false));
    final left = widget.sessions.listen((count) {
      if (count == 0) end(true);
    });
    if (widget.sessions.value == 0) end(true);
    try {
      return await result.future;
    } finally {
      late.cancel();
      left.cancel();
    }
  }

  /// Asks before "Back" sends somebody away. The question goes when they leave by themselves.
  Future<bool> _end() async =>
      await showOurDialogUntil<bool>(
        context,
        widget.words(),
        (context) => EndView(onAnswer: (end) => Navigator.of(context).pop(end)),
        sessions: widget.sessions,
        over: (count) => count == 0,
      ) ??
      false;

  @override
  Widget build(BuildContext context) => Obx(() {
        final side = openSide.value;
        final words = widget.words();
        return OurScreen(
          words: words,
          background: Look.section,
          child: FocusScope(
            // A new screen starts at its beginning, also for the keyboard.
            key: ValueKey(side),
            autofocus: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _top(words, side),
                Expanded(
                  child: switch (side) {
                    Side.choice => _choice(words),
                    Side.getHelp => _ending
                        ? Center(
                            child: Text(
                              words.ending,
                              key: const Key('ending'),
                              style: Look.body,
                            ),
                          )
                        : widget.getHelp(context),
                    Side.giveHelp => widget.giveHelp(context),
                  },
                ),
                // Never scrolled away. "Get help" shows it itself, with its button.
                if (side != Side.getHelp || _ending) _permanentLine(words),
              ],
            ),
          ),
        );
      });

  /// Wraps, so that large text pushes nothing out of the window.
  Widget _top(Words words, Side side) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 6,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (side != Side.choice) ...[
                  TextButton.icon(
                    key: const Key('back'),
                    onPressed: _back,
                    icon: const Icon(Icons.arrow_back, size: 18),
                    label: Text(words.back),
                  ),
                  const SizedBox(width: 10),
                ],
                Logo(height: side == Side.choice ? 38 : 30),
              ],
            ),
            LanguageSwitch(hindi: words.hindi, onChanged: widget.onLanguage),
          ],
        ),
      );

  Widget _choice(Words words) => LayoutBuilder(
        builder: (context, space) {
          final scale = MediaQuery.textScalerOf(context).scale(1);
          // Then it scrolls with the rest instead of covering it.
          final low = space.maxHeight < 400 * scale;
          final about = TextButton(
            key: const Key('about'),
            style: ButtonStyle(
              foregroundColor: WidgetStateProperty.all(Look.muted),
            ),
            onPressed: widget.onAbout,
            child: Text(words.about),
          );
          final wide = space.maxWidth >= 620 * (scale > 1.3 ? 1.6 : 1);
          final get = _card(
            Side.getHelp,
            words.chooseGet,
            words.chooseGetMore,
            wide,
          );
          final give = _card(
            Side.giveHelp,
            words.chooseGive,
            words.chooseGiveMore,
            wide,
          );
          return Column(
            children: [
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: wide ? 680 : 420),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              words.hello,
                              textAlign: TextAlign.center,
                              style: Look.title.copyWith(
                                fontSize: wide ? 28 : 21,
                                fontWeight: FontWeight.w800,
                                height: words.hindi ? 1.4 : 1.2,
                                letterSpacing: words.hindi ? 0 : -0.5,
                              ),
                            ),
                          ),
                          SizedBox(height: wide ? 28 : 16),
                          if (wide)
                            IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(child: get),
                                  const SizedBox(width: 20),
                                  Expanded(child: give),
                                ],
                              ),
                            )
                          else ...[
                            get,
                            const SizedBox(height: 14),
                            give,
                          ],
                          const SizedBox(height: 20),
                          _door(words),
                          if (low) about,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (!low)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: about,
                ),
            ],
          );
        },
      );

  /// Never "nobody can connect" when that is not certain.
  Widget _door(Words words) => _permanent == Permanent.off
      ? Text(
          words.closedDoor,
          key: const Key('closed-door'),
          textAlign: TextAlign.center,
          style: Look.label,
        )
      : const SizedBox(height: 20);

  Widget _permanentLine(Words words) =>
      PermanentLine.of(_permanent, words) ?? const SizedBox();

  Widget _card(Side side, String title, String more, bool wide) {
    final picture = DeskPicture(
      helping: side == Side.giveHelp,
      width: wide ? 96 : 68,
    );
    final texts = [
      Text(
        title,
        style: Look.title.copyWith(fontSize: wide ? 23 : 19),
      ),
      const SizedBox(height: 4),
      Text(
        more,
        textAlign: wide ? TextAlign.center : TextAlign.start,
        style: Look.body.copyWith(fontSize: 14.5),
      ),
    ];
    return DecoratedBox(
      decoration: Sheet.decoration,
      child: OutlinedButton(
        key: Key(side.name),
        style: ButtonStyle(
          padding: WidgetStateProperty.all(
            wide
                ? const EdgeInsets.fromLTRB(24, 30, 24, 28)
                : const EdgeInsets.all(18),
          ),
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          ),
          side: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.focused)
                ? const BorderSide(color: Look.heading, width: 2.5)
                : states.contains(WidgetState.hovered)
                    ? const BorderSide(color: Look.blue, width: 2)
                    : const BorderSide(color: Look.line),
          ),
        ),
        onPressed: () => openSide.value = side,
        child: wide
            ? Column(children: [picture, const SizedBox(height: 18), ...texts])
            : Row(
                children: [
                  picture,
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: texts,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// One plain line at the bottom of every screen while permanent access is on or its state is not
/// known.
class PermanentLine extends StatelessWidget {
  const PermanentLine._(this.text, {required this.known, this.onChange});

  static PermanentLine? of(
    Permanent state,
    Words words, {
    VoidCallback? onChange,
  }) =>
      switch (state) {
        Permanent.on => PermanentLine._(
            words.permanentIsOn,
            known: true,
            onChange: onChange,
          ),
        Permanent.unknown => PermanentLine._(
            words.permanentUnknown,
            known: false,
            onChange: onChange,
          ),
        _ => null,
      };

  final String text;
  final bool known;
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
        child: Row(
          key: const Key('permanent-line'),
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              known ? Icons.check_circle : Icons.help_outline,
              size: 17,
              color: known ? Look.green : Look.amberText,
            ),
            const SizedBox(width: 7),
            Flexible(child: Text(text, style: Look.label)),
            if (onChange != null)
              TextButton(
                key: const Key('permanent'),
                onPressed: onChange,
                child: Text(Words.of(context).change),
              ),
          ],
        ),
      );
}

/// "Back" while somebody is connected.
class EndView extends StatelessWidget {
  const EndView({super.key, required this.onAnswer});

  final ValueChanged<bool> onAnswer;

  @override
  Widget build(BuildContext context) {
    final words = Words.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(words.endAsk, key: const Key('end-ask'), style: Look.title),
        const SizedBox(height: 16),
        ElevatedButton(
          key: const Key('end-yes'),
          onPressed: () => onAnswer(true),
          child: Text(words.endYes),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          key: const Key('end-no'),
          onPressed: () => onAnswer(false),
          child: Text(words.endNo),
        ),
      ],
    );
  }
}
