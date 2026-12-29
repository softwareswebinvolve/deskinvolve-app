import 'package:flutter/material.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:get/get.dart';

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

/// The picture, or a plain background over all of it. Messages are shown above this.
class CoveredPicture extends StatelessWidget {
  const CoveredPicture({super.key, required this.hidden, required this.child});

  final RxBool hidden;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.passthrough,
        children: [
          child,
          Positioned.fill(
            child: Obx(
              () => hidden.value
                  ? const ColoredBox(
                      key: Key('cover'),
                      color: kColorCanvas,
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ],
      );
}
