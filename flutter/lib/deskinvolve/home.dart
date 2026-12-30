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
    required this.onLanguage,
    required this.onAbout,
    this.onBack,
  });

  final Words Function() words;
  final WidgetBuilder getHelp;
  final WidgetBuilder giveHelp;

  /// The core's answer whether permanent access is on.
  final Future<String> Function() permanent;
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

  void _back() {
    widget.onBack?.call(openSide.value);
    openSide.value = Side.choice;
  }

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
                    Side.getHelp => widget.getHelp(context),
                    Side.giveHelp => widget.giveHelp(context),
                  },
                ),
                // Everywhere the same; "Get help" says it itself, with its button.
                if (side == Side.giveHelp && _permanentLine(words) != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                    child: _permanentLine(words),
                  ),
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
  Widget _door(Words words) {
    if (_permanent == Permanent.checking) return const SizedBox(height: 20);
    return _permanentLine(words) ??
        Text(
          words.closedDoor,
          key: const Key('closed-door'),
          textAlign: TextAlign.center,
          style: Look.label,
        );
  }

  Widget? _permanentLine(Words words) => switch (_permanent) {
        Permanent.on => PermanentLine(words.permanentIsOn, known: true),
        Permanent.unknown =>
          PermanentLine(words.permanentUnknown, known: false),
        _ => null,
      };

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

/// One plain line, wherever permanent access is on or its state is not known.
class PermanentLine extends StatelessWidget {
  const PermanentLine(this.text, {super.key, required this.known});

  final String text;
  final bool known;

  @override
  Widget build(BuildContext context) => Row(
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
        ],
      );
}
