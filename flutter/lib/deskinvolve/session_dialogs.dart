import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'look.dart';
import 'picture.dart';
import 'words.dart';

/// What the connecting person sees until the other screen appears: they wait for Accept, and can
/// type a password instead.
class AskInView extends StatefulWidget {
  const AskInView({
    super.key,
    required this.wrongPassword,
    required this.passwordFirst,
    required this.onPassword,
    required this.onCancel,
  });

  /// The last password was refused.
  final bool wrongPassword;

  /// "Use password" was chosen already.
  final bool passwordFirst;
  final ValueChanged<String> onPassword;
  final VoidCallback onCancel;

  @override
  State<AskInView> createState() => _AskInViewState();
}

class _AskInViewState extends State<AskInView> {
  final _password = TextEditingController();
  late var _open = widget.wrongPassword || widget.passwordFirst;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  void _send() {
    // The one-time password is shown with wide letter spacing, so spaces may be typed too.
    final password = _password.text.replaceAll(' ', '');
    if (password.isNotEmpty) widget.onPassword(password);
  }

  @override
  Widget build(BuildContext context) {
    final words = Words.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.wrongPassword)
          Text(
            words.wrongPassword,
            key: const Key('wrong-password'),
            style: Look.body.copyWith(
              color: Look.red,
              fontWeight: FontWeight.w600,
            ),
          )
        else ...[
          Row(
            children: [
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(words.waitAccept, style: Look.title)),
            ],
          ),
          const SizedBox(height: 6),
          Text(words.waitAcceptMore),
        ],
        const SizedBox(height: 14),
        if (!_open)
          OutlinedButton(
            key: const Key('password-instead'),
            onPressed: () => setState(() => _open = true),
            child: Text(words.passwordInstead),
          )
        else ...[
          TextField(
            key: const Key('their-password'),
            controller: _password,
            autofocus: true,
            autocorrect: false,
            enableSuggestions: false,
            onSubmitted: (_) => _send(),
            style: const TextStyle(
              fontSize: 20,
              letterSpacing: 2,
              fontFeatures: Look.plainLetters,
              fontWeight: FontWeight.w600,
              color: Look.heading,
            ),
            decoration: InputDecoration(
              labelText: words.theirPassword,
              labelStyle: Look.label.copyWith(letterSpacing: 0),
            ),
          ),
          const SizedBox(height: 14),
          ElevatedButton(
            key: const Key('send-password'),
            onPressed: _send,
            child: Text(words.connect),
          ),
        ],
        TextButton(onPressed: widget.onCancel, child: Text(words.cancel)),
      ],
    );
  }
}

/// Our fonts, colours and buttons for upstream's dialogs in a session window. The rest of their
/// theme stays, because they read their own extensions from it.
class SessionDialogLook extends StatelessWidget {
  const SessionDialogLook({
    super.key,
    required this.hidden,
    required this.waiting,
    required this.child,
  });

  /// As in [CoveredPicture]. A shade would make our light background grey, so there is one only
  /// over a picture.
  final RxBool hidden;
  final RxBool waiting;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        textTheme: theme.textTheme.apply(
          fontFamily: Look.font,
          fontFamilyFallback: Look.fallback,
          bodyColor: Look.heading,
          displayColor: Look.heading,
        ),
        colorScheme: theme.colorScheme.copyWith(
          primary: Look.blue,
          secondary: Look.blue,
        ),
        elevatedButtonTheme: Look.theme.elevatedButtonTheme,
        outlinedButtonTheme: Look.theme.outlinedButtonTheme,
        textButtonTheme: Look.theme.textButtonTheme,
        inputDecorationTheme: Look.theme.inputDecorationTheme,
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: Obx(
              () => ColoredBox(
                key: const Key('shade'),
                color: CoveredPicture.covered(hidden, waiting)
                    ? Colors.transparent
                    : Colors.black12,
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}
