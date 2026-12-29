import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hbb/common.dart';
import 'package:window_manager/window_manager.dart';
import 'package:window_size/window_size.dart' show getScreenList;

/// Where windows go: never larger than the screen, and never with the title bar outside it.

/// What programs may use of every screen: without task bar, menu bar and Dock.
Future<List<Rect>> freeAreas() async => [
      for (final screen in await getScreenList())
        // Windows reports screens in pixels and windows in scaled units.
        if (isWindows)
          Rect.fromLTRB(
            screen.visibleFrame.left / screen.scaleFactor,
            screen.visibleFrame.top / screen.scaleFactor,
            screen.visibleFrame.right / screen.scaleFactor,
            screen.visibleFrame.bottom / screen.scaleFactor,
          )
        else
          screen.visibleFrame,
    ];

/// The screen that shows most of the window, or the first one.
Rect? screenOf(Rect window, List<Rect> screens) {
  if (screens.isEmpty) return null;
  double shown(Rect screen) {
    final part = screen.intersect(window);
    return part.width > 0 && part.height > 0 ? part.width * part.height : 0;
  }

  return screens.reduce(
    (best, next) => shown(next) > shown(best) ? next : best,
  );
}

/// Where a window has to be so that all of it (or its top left part, on a small screen) can be
/// seen.
Offset insideAScreen(Rect window, List<Rect> screens) {
  final screen = screenOf(window, screens);
  if (screen == null) return window.topLeft;
  return Offset(
    max(screen.left, min(window.left, screen.right - window.width)),
    max(screen.top, min(window.top, screen.bottom - window.height)),
  );
}

/// [wanted], or as much of it as fits on the screen the window is on.
Rect fitted(Rect window, Size wanted, List<Rect> screens) {
  final screen = screenOf(window, screens);
  if (screen == null) return window.topLeft & wanted;
  final size = Size(
    min(wanted.width, screen.width),
    min(wanted.height, screen.height),
  );
  return insideAScreen(window.topLeft & size, [screen]) & size;
}

/// Gives the main window the [wanted] size, or its own, as far as the screen allows.
Future<void> fitMainWindow({Size? wanted}) async {
  if (await windowManager.isMaximized() || await windowManager.isFullScreen()) {
    return;
  }
  final window = await windowManager.getBounds();
  final fit = fitted(window, wanted ?? window.size, await freeAreas());
  bool differs(double a, double b) => (a - b).abs() >= 1;
  if (differs(fit.width, window.width) || differs(fit.height, window.height)) {
    await windowManager.setSize(fit.size);
  }
  if (differs(fit.left, window.left) || differs(fit.top, window.top)) {
    await windowManager.setPosition(fit.topLeft);
  }
}

/// Fits the main window again when the scaling, the resolution or the monitors change.
class FitsScreen extends StatefulWidget {
  const FitsScreen({super.key, this.wanted, required this.child});

  final Size Function()? wanted;
  final Widget child;

  @override
  State<FitsScreen> createState() => _FitsScreenState();
}

class _FitsScreenState extends State<FitsScreen> {
  late final Timer _timer;
  List<Rect>? _screens;
  double? _scale;

  @override
  void initState() {
    super.initState();
    // Not every change sends an event, for example a task bar that grows.
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _check());
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  Future<void> _check() async {
    if (!mounted) return;
    // Also changes when the window is moved to a monitor with another scaling.
    final scale = View.of(context).devicePixelRatio;
    try {
      final screens = await freeAreas();
      final changed = _screens != null &&
          (scale != _scale || !listEquals(_screens, screens));
      _screens = screens;
      _scale = scale;
      if (changed) await fitMainWindow(wanted: widget.wanted?.call());
    } catch (e) {
      debugPrint('Cannot fit the window to the screen: $e');
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
