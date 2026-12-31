import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'look.dart';

/// Keeps the other computer's picture off the screen from the moment a session ends until the
/// first frame of the next one. What was on that screen is private.
class PictureGuard {
  PictureGuard(this._forget);

  /// Throws away what is left of the old picture.
  final VoidCallback _forget;
  final hidden = false.obs;
  bool _over = false;

  /// The session has ended or is being started again.
  void sessionOver() {
    _over = true;
    hidden.value = true;
    _forget();
  }

  /// The other computer has let us in (again). Its first frame is still to come.
  void connected() => _over = false;

  /// Whether this frame may be shown. Late frames of the old session may not.
  bool newFrame() {
    if (_over) return false;
    if (hidden.value) {
      _forget();
      hidden.value = false;
    }
    return true;
  }
}

/// The picture, or our light background over all of it. Messages are shown above this.
class CoveredPicture extends StatelessWidget {
  const CoveredPicture({
    super.key,
    required this.hidden,
    this.waiting,
    required this.child,
  });

  final RxBool hidden;

  /// The first frame is still to come, so there is nothing but black below.
  final RxBool? waiting;
  final Widget child;

  static const fade = Duration(milliseconds: 150);

  /// Both are read, so that an `Obx` around this notices a change of either.
  static bool covered(RxBool hidden, RxBool? waiting) {
    final over = hidden.value;
    return (waiting?.value ?? false) || over;
  }

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.passthrough,
        children: [
          child,
          Positioned.fill(
            child: Obx(() {
              final covered = CoveredPicture.covered(hidden, waiting);
              return Stack(
                fit: StackFit.expand,
                children: [
                  // Only softens the change to the first frame, which may take a moment to be drawn.
                  // The session window builds all of this anew at that frame, so it starts light.
                  TweenAnimationBuilder<double>(
                    tween: Tween(
                      begin: covered || waiting != null ? 1 : 0,
                      end: covered ? 1 : 0,
                    ),
                    duration: fade,
                    builder: (_, light, __) => light == 0
                        ? const SizedBox.shrink()
                        : IgnorePointer(
                            child: Opacity(
                              key: const Key('cover-fade'),
                              opacity: light,
                              child: const ColoredBox(color: Look.section),
                            ),
                          ),
                  ),
                  // Covers at once: what was on that screen is private.
                  if (covered)
                    const ColoredBox(key: Key('cover'), color: Look.section),
                ],
              );
            }),
          ),
        ],
      );
}
