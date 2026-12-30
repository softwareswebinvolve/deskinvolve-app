import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'look.dart';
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
    required this.onLanguage,
    this.onBack,
  });

  final Words Function() words;
  final WidgetBuilder getHelp;
  final WidgetBuilder giveHelp;
  final ValueChanged<bool> onLanguage;

  /// With the side that is left.
  final void Function(Side side)? onBack;

  @override
  State<HomeSides> createState() => _HomeSidesState();
}

class _HomeSidesState extends State<HomeSides> {
  @override
  void dispose() {
    openSide.value = Side.choice;
    super.dispose();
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
          child: side == Side.choice
              ? _choice(words)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 12, top: 6),
                      child: TextButton.icon(
                        key: const Key('back'),
                        onPressed: _back,
                        icon: const Icon(Icons.arrow_back, size: 17),
                        label: Text(words.back),
                      ),
                    ),
                    Expanded(
                      child: side == Side.getHelp
                          ? Center(
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 440),
                                child: widget.getHelp(context),
                              ),
                            )
                          : widget.giveHelp(context),
                    ),
                  ],
                ),
        );
      });

  Widget _choice(Words words) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Logo(),
                    LanguageSwitch(
                      hindi: words.hindi,
                      onChanged: widget.onLanguage,
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Text(words.hello, style: Look.title),
                const SizedBox(height: 16),
                _card(Side.getHelp, words.chooseGet, words.chooseGetMore),
                const SizedBox(height: 12),
                _card(Side.giveHelp, words.chooseGive, words.chooseGiveMore),
              ],
            ),
          ),
        ),
      );

  Widget _card(Side side, String title, String more) => OutlinedButton(
        key: Key(side.name),
        onPressed: () => openSide.value = side,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            children: [
              Text(title, style: Look.title),
              const SizedBox(height: 4),
              Text(more, style: Look.small, textAlign: TextAlign.center),
            ],
          ),
        ),
      );
}
