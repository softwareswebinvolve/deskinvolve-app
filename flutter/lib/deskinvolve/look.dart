import 'package:flutter/material.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'words.dart';

/// Colours and small parts shared by our screens (see brand/BRAND.md of the project).
class Look {
  static const blue = Color(0xFF2962FF);
  static const blueHover = Color(0xFF1E4FD6);
  static const tint = Color(0xFFEAF0FF);
  static const heading = Color(0xFF0E1730);
  static const text = Color(0xFF3A4256);
  static const muted = Color(0xFF6B7280);
  static const section = Color(0xFFF5F8FF);
  static const line = Color(0xFFD9E1F2);
  static const green = Color(0xFF15803D);
  static const amberText = Color(0xFF7A4B00);
  static const amberTint = Color(0xFFFFF6E0);
  static const red = Color(0xFFC62828);

  static const font = 'PlusJakartaSans';

  /// Hindi letters come from the system: Kohinoor on a Mac, Nirmala on Windows.
  static const fallback = [
    'Kohinoor Devanagari',
    'Nirmala UI',
    'Noto Sans Devanagari',
  ];

  static final theme = ThemeData(
    useMaterial3: false,
    brightness: Brightness.light,
    fontFamily: font,
    fontFamilyFallback: fallback,
    colorScheme: const ColorScheme.light(primary: blue, secondary: blue),
    scaffoldBackgroundColor: Colors.white,
    textSelectionTheme: const TextSelectionThemeData(cursorColor: blue),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ButtonStyle(
        elevation: WidgetStateProperty.all(0),
        foregroundColor: WidgetStateProperty.all(Colors.white),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? muted
              : states.contains(WidgetState.hovered)
                  ? blueHover
                  : blue,
        ),
        textStyle: WidgetStateProperty.all(
          const TextStyle(
            fontFamily: font,
            fontFamilyFallback: fallback,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        padding: WidgetStateProperty.all(
          const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        ),
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: blue,
        side: const BorderSide(color: blue),
        textStyle: const TextStyle(
          fontFamily: font,
          fontFamilyFallback: fallback,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: blue,
        textStyle: const TextStyle(
          fontFamily: font,
          fontFamilyFallback: fallback,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: Colors.white,
      hintStyle: const TextStyle(color: muted, fontWeight: FontWeight.w400),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: _border(line),
      enabledBorder: _border(line),
      focusedBorder: _border(blue),
    ),
  );

  static OutlineInputBorder _border(Color color) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: color),
      );

  static const title = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: heading,
  );
  static const body = TextStyle(fontSize: 14, height: 1.45, color: text);
  static const label = TextStyle(fontSize: 14, height: 1.35, color: muted);
  static const small = TextStyle(fontSize: 12.5, height: 1.4, color: muted);

  /// For IDs and passwords people read out: without this the font turns "4x" into "4×".
  static const plainLetters = [
    FontFeature.disable('calt'),
    FontFeature.disable('liga'),
  ];

  /// Groups of three, as people read an ID out loud.
  static String grouped(String id) => RegExp(r'^[0-9]+$').hasMatch(id)
      ? id
          .split('')
          .reversed
          .join()
          .replaceAllMapped(RegExp(r'.{3}(?=.)'), (m) => '${m[0]} ')
          .split('')
          .reversed
          .join()
      : id;
}

/// Puts one of our screens into our colours, font and language.
class OurScreen extends StatelessWidget {
  const OurScreen({
    super.key,
    required this.words,
    required this.child,
    this.background = Colors.white,
  });

  final Words words;
  final Widget child;
  final Color background;

  @override
  Widget build(BuildContext context) => Theme(
        data: Look.theme,
        child: WordsScope(
          words: words,
          child: Material(
            color: background,
            textStyle: Look.body.copyWith(
              fontFamily: Look.font,
              fontFamilyFallback: Look.fallback,
            ),
            child: child,
          ),
        ),
      );
}

class Logo extends StatelessWidget {
  const Logo({super.key, this.height = 38, this.under});

  final double height;

  /// "Support" or "Team"
  final String? under;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'DeskInvolve ${under ?? ''}',
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SvgPicture.asset(
              'assets/deskinvolve_mark.svg',
              width: height,
              height: height,
            ),
            const SizedBox(width: 9),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Desk',
                  style: TextStyle(
                    fontSize: height * 0.44,
                    height: 1.08,
                    fontWeight: FontWeight.w800,
                    color: Look.heading,
                  ),
                ),
                Text(
                  'Involve',
                  style: TextStyle(
                    fontSize: height * 0.44,
                    height: 1.08,
                    fontWeight: FontWeight.w400,
                    color: Look.heading,
                  ),
                ),
              ],
            ),
            if (under != null) ...[
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Look.tint,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  under!,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Look.blueHover,
                  ),
                ),
              ),
            ],
          ],
        ),
      );
}

class LanguageSwitch extends StatelessWidget {
  const LanguageSwitch({
    super.key,
    required this.hindi,
    required this.onChanged,
  });

  final bool hindi;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget side(String label, bool value) {
      final on = hindi == value;
      return Semantics(
        button: true,
        selected: on,
        child: InkWell(
          borderRadius: BorderRadius.circular(7),
          onTap: () => onChanged(value),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: on ? Look.tint : Colors.transparent,
              borderRadius: BorderRadius.circular(7),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: on ? Look.blueHover : Look.muted,
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [side('English', false), side('हिन्दी', true)],
    );
  }
}

class Dot extends StatelessWidget {
  const Dot(this.color, {super.key});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.color = Look.section});

  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
        ),
        child: child,
      );
}

/// A dialog that leaves the title bar free: one click on X closes the app, not the dialog.
class _OurDialogRoute<T> extends DialogRoute<T> {
  _OurDialogRoute({
    required super.context,
    required super.builder,
    required super.themes,
    required this.clickOutsideCloses,
    // Also what makes Esc close it.
  }) : super(barrierDismissible: true);

  final bool clickOutsideCloses;

  @override
  Widget buildModalBarrier() => Padding(
        padding: const EdgeInsets.only(top: kDesktopRemoteTabBarHeight),
        child: AbsorbPointer(
          absorbing: !clickOutsideCloses,
          child: super.buildModalBarrier(),
        ),
      );
}

/// Opens one of our screens as a dialog in our colours and language. Esc closes it without an
/// answer.
Future<T?> showOurDialog<T>(
  BuildContext context,
  Words words,
  WidgetBuilder builder, {
  double width = 420,
  bool clickOutsideCloses = true,
}) =>
    Navigator.of(context, rootNavigator: true).push(_OurDialogRoute<T>(
      context: context,
      themes: InheritedTheme.capture(
        from: context,
        to: Navigator.of(context, rootNavigator: true).context,
      ),
      clickOutsideCloses: clickOutsideCloses,
      builder: (_) => Dialog(
        insetPadding: const EdgeInsets.fromLTRB(
          16,
          kDesktopRemoteTabBarHeight + 8,
          16,
          16,
        ),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: SizedBox(
          width: width,
          child: OurScreen(
            words: words,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Builder(builder: builder),
            ),
          ),
        ),
      ),
    ));

/// A window that comes back later starts without an old dialog.
void closeDialogs(BuildContext context) =>
    Navigator.of(context, rootNavigator: true)
        .popUntil((route) => route is! _OurDialogRoute);
