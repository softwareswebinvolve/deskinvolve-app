import 'package:flutter/material.dart';
import 'package:get/get.dart';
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
  static const off = Color(0xFFE8ECF4);
  static const edge = Color(0xFFB9C6E6);
  static const green = Color(0xFF15803D);
  static const amberText = Color(0xFF7A4B00);
  static const amberTint = Color(0xFFFFF6E0);
  static const red = Color(0xFFC62828);

  /// The dot of the logo. On our screens, as on the website, it is the person who helps.
  static const purple = Color(0xFF6F3DFF);
  static const purpleTint = Color(0xFFF1ECFF);

  static const font = 'PlusJakartaSans';

  /// Hindi letters come from the system: Kohinoor on a Mac, Nirmala on Windows.
  static const fallback = [
    'Kohinoor Devanagari',
    'Nirmala UI',
    'Noto Sans Devanagari',
  ];

  static final theme = ThemeData(
    useMaterial3: false,
    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    brightness: Brightness.light,
    fontFamily: font,
    fontFamilyFallback: fallback,
    colorScheme: const ColorScheme.light(primary: blue, secondary: blue),
    scaffoldBackgroundColor: Colors.white,
    textSelectionTheme: const TextSelectionThemeData(cursorColor: blue),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ButtonStyle(
        elevation: WidgetStateProperty.all(0),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.disabled) ? text : Colors.white,
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? off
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
        side: _focusRing(Colors.transparent),
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: blueHover,
        backgroundColor: Colors.white,
        textStyle: const TextStyle(
          fontFamily: font,
          fontFamilyFallback: fallback,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ).copyWith(side: _focusRing(edge)),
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
      ).copyWith(side: _focusRing(Colors.transparent)),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(side: _focusRing(Colors.transparent)),
    ),
    // Used by an icon button without Material 3.
    focusColor: const Color(0x332962FF),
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

  /// Anybody who uses the keyboard has to see where they are.
  static WidgetStateProperty<BorderSide> _focusRing(Color otherwise) =>
      WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.focused)
            ? const BorderSide(color: heading, width: 2.5)
            : BorderSide(color: otherwise),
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
  Widget build(BuildContext context) => MediaQuery(
        // The rest of the app keeps its size. Our screens follow the size of text that the person
        // has chosen for the computer.
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(
            View.of(context).platformDispatcher.textScaleFactor.clamp(1, 2),
          ),
        ),
        child: Theme(
          data: Look.theme,
          child: WordsScope(
            words: words,
            child: Material(
              // A see-through screen must not swallow presses meant for what is behind it.
              type: background == Colors.transparent
                  ? MaterialType.transparency
                  : MaterialType.canvas,
              color: background,
              textStyle: Look.body.copyWith(
                fontFamily: Look.font,
                fontFamilyFallback: Look.fallback,
              ),
              child: child,
            ),
          ),
        ),
      );
}

class Logo extends StatelessWidget {
  const Logo({super.key, this.height = 38});

  final double height;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'DeskInvolve',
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
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    fontSize: height * 0.44,
                    height: 1.08,
                    fontWeight: FontWeight.w800,
                    color: Look.heading,
                  ),
                ),
                Text(
                  'Involve',
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    fontSize: height * 0.44,
                    height: 1.08,
                    fontWeight: FontWeight.w400,
                    color: Look.heading,
                  ),
                ),
              ],
            ),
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
        child: TextButton(
          style: ButtonStyle(
            foregroundColor: WidgetStateProperty.all(
              on ? Look.blueHover : Look.text,
            ),
            backgroundColor: WidgetStateProperty.all(
              on ? Colors.white : Colors.transparent,
            ),
            padding: WidgetStateProperty.all(
              const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            minimumSize: WidgetStateProperty.all(const Size(0, 32)),
            shape: WidgetStateProperty.all(const StadiumBorder()),
          ),
          onPressed: () => onChanged(value),
          child: Text(label),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: const ShapeDecoration(
        color: Look.tint,
        shape: StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [side('English', false), side('हिन्दी', true)],
      ),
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

/// The white card that holds what a screen is about.
class Sheet extends StatelessWidget {
  const Sheet({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });

  final Widget child;
  final EdgeInsets padding;

  static final decoration = BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(18),
    border: Border.all(color: Look.line),
    boxShadow: const [
      BoxShadow(
        color: Color(0x242962FF),
        blurRadius: 32,
        spreadRadius: -12,
        offset: Offset(0, 14),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding,
        decoration: decoration,
        child: child,
      );
}

/// Their desk and the person who helps, as in the logo: on the way in, or already pointing.
class DeskPicture extends StatelessWidget {
  const DeskPicture({super.key, required this.helping, this.width = 84});

  final bool helping;
  final double width;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: CustomPaint(
          size: Size(width, width * 0.75),
          painter: _DeskPainter(helping),
        ),
      );
}

class _DeskPainter extends CustomPainter {
  const _DeskPainter(this.helping);

  final bool helping;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 84);
    final screen = RRect.fromRectAndRadius(
      const Rect.fromLTWH(4, 5, 62, 42),
      const Radius.circular(8),
    );
    canvas.drawRRect(
      screen,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1FD4F5), Look.blue, Look.purple],
          stops: [0, 0.55, 1.3],
        ).createShader(screen.outerRect),
    );
    final stand = Paint()
      ..color = Look.blue
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(35, 47), const Offset(35, 55), stand);
    canvas.drawLine(const Offset(23, 57), const Offset(47, 57), stand);
    final white = Paint()..color = Colors.white;
    final purple = Paint()..color = Look.purple;
    if (helping) {
      final pointer = Path()
        ..moveTo(28, 14)
        ..lineTo(28, 38)
        ..lineTo(34, 32.5)
        ..lineTo(38.5, 41)
        ..lineTo(43, 38.6)
        ..lineTo(38.8, 30.6)
        ..lineTo(46, 29.5)
        ..close();
      canvas.drawPath(pointer, white);
      canvas.drawCircle(const Offset(70, 48), 13, white);
      canvas.drawCircle(const Offset(70, 48), 10, purple);
    } else {
      // The ID, waiting to be read out.
      for (final x in [15.0, 30.0, 45.0]) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, 23, 11, 6),
            const Radius.circular(3),
          ),
          white,
        );
      }
      canvas.drawCircle(const Offset(66, 47), 9, white);
      canvas.drawCircle(const Offset(66, 47), 6.5, purple);
    }
  }

  @override
  bool shouldRepaint(_DeskPainter old) => old.helping != helping;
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

/// The same, but closes without an answer as soon as [sessions] is a number that [over] picks.
Future<T?> showOurDialogUntil<T>(
  BuildContext context,
  Words words,
  WidgetBuilder builder, {
  required RxInt sessions,
  required bool Function(int count) over,
}) async {
  BuildContext? inside;
  final watch = ever(sessions, (count) {
    final open = inside;
    if (over(count) && open != null && open.mounted) Navigator.of(open).pop();
  });
  try {
    return await showOurDialog<T>(context, words, (context) {
      inside = context;
      return builder(context);
    });
  } finally {
    watch.dispose();
  }
}

/// A window that comes back later starts without an old dialog.
void closeDialogs(BuildContext context) =>
    Navigator.of(context, rootNavigator: true)
        .popUntil((route) => route is! _OurDialogRoute);
