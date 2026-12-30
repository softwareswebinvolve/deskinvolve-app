import 'package:flutter/material.dart';
import 'package:flutter_hbb/common/formatter/id_formatter.dart';

import 'links.dart';
import 'look.dart';
import 'quality.dart';
import 'words.dart';

class RecentComputer {
  const RecentComputer({
    required this.id,
    required this.name,
    required this.online,
  });

  final String id;

  /// Empty when unknown.
  final String name;
  final bool online;
}

class TeamHomeView extends StatefulWidget {
  const TeamHomeView({
    super.key,
    required this.recent,
    required this.quality,
    required this.staffName,
    this.starting = false,
    this.refusal,
    required this.updateReady,
    required this.needsPermission,
    required this.onConnect,
    required this.onPassword,
    required this.onFiles,
    required this.onRemove,
    required this.onQuality,
    required this.onStaffName,
    required this.nameAllowed,
    required this.onFixPermission,
    required this.onAbout,
    required this.onUpdate,
  });

  final List<RecentComputer> recent;
  final Quality quality;
  final String staffName;

  /// Connect was pressed, and this app is still starting.
  final bool starting;

  /// Why this computer could not connect after the last press, and what to do.
  final String? refusal;
  final bool updateReady;
  final bool needsPermission;

  /// Always called with a checked, digits-only ID.
  /// Until the answer is there, every other press on a Connect does nothing.
  final Future<void> Function(String id) onConnect;

  /// The same, but the password is typed first instead of waiting for Accept.
  final Future<void> Function(String id) onPassword;
  final Future<void> Function(String id) onFiles;

  /// Asks before it removes anything.
  final void Function(RecentComputer computer) onRemove;
  final ValueChanged<Quality> onQuality;
  final ValueChanged<String> onStaffName;

  /// The other computer refuses some names; better to say so here.
  final bool Function(String name) nameAllowed;
  final VoidCallback onFixPermission;
  final VoidCallback onAbout;
  final VoidCallback onUpdate;

  @override
  State<TeamHomeView> createState() => _TeamHomeViewState();
}

class _TeamHomeViewState extends State<TeamHomeView> {
  final _id = TextEditingController();
  late final _staffName = TextEditingController(text: widget.staffName);
  final _nameFocus = FocusNode();
  final _idFocus = FocusNode();
  var _wrong = false;
  var _busy = false;
  String? _nameProblem;

  /// Once it is known, one line is enough.
  late var _nameOpen =
      widget.staffName.isEmpty || !widget.nameAllowed(widget.staffName);

  @override
  void dispose() {
    _id.dispose();
    _staffName.dispose();
    _nameFocus.dispose();
    _idFocus.dispose();
    super.dispose();
  }

  /// Nobody connects without a name: it is what the other person sees before Accept.
  void _withName(VoidCallback go) {
    final words = Words.of(context);
    final name = _staffName.text.trim();
    final problem = name.isEmpty
        ? words.nameFirst
        : widget.nameAllowed(name)
            ? null
            : words.nameNotAllowed;
    setState(() {
      _nameProblem = problem;
      _nameOpen = problem != null;
    });
    if (problem == null) {
      go();
    } else {
      _nameFocus.requestFocus();
    }
  }

  Future<void> _one(Future<void> Function() go) async {
    if (_busy) return;
    _busy = true;
    try {
      await go();
    } finally {
      _busy = false;
    }
  }

  void _connect({bool password = false}) {
    if (_busy || widget.starting) return;
    final id = typedComputerId(_id.text);
    setState(() => _wrong = id == null);
    if (id == null) {
      _idFocus.requestFocus();
      return;
    }
    _withName(
      () => _one(() => password ? widget.onPassword(id) : widget.onConnect(id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final words = Words.of(context);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        // Not a lazy list, so that the keyboard reaches everything.
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.updateReady)
                _notice(words.update, words.download, widget.onUpdate),
              if (widget.needsPermission)
                _notice(words.macKeysAsk, words.showMe, widget.onFixPermission),
              Sheet(
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 14),
                child: _connectPanel(words),
              ),
              const SizedBox(height: 22),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  words.recent,
                  style: Look.title.copyWith(fontSize: 16),
                ),
              ),
              const SizedBox(height: 8),
              if (widget.recent.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(words.noRecent, style: Look.label),
                )
              else
                Sheet(
                  padding: const EdgeInsets.fromLTRB(18, 4, 8, 4),
                  child: Column(
                    children: [
                      for (final (i, computer) in widget.recent.indexed) ...[
                        if (i > 0) const Divider(height: 1, color: Look.line),
                        _computer(words, computer),
                      ],
                    ],
                  ),
                ),
              const SizedBox(height: 14),
              _picture(words),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: widget.onAbout,
                  child: Text(words.about),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _notice(String text, String button, VoidCallback onPressed) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Panel(
          color: Look.tint,
          child: Row(
            children: [
              Expanded(child: Text(text)),
              const SizedBox(width: 8),
              TextButton(onPressed: onPressed, child: Text(button)),
            ],
          ),
        ),
      );

  Widget _connectPanel(Words words) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(words.connectTitle, style: Look.title.copyWith(fontSize: 20)),
          const SizedBox(height: 4),
          Text(words.howItWorks, style: Look.label),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, space) {
              final scale = MediaQuery.textScalerOf(context).scale(1);
              final button = ElevatedButton(
                key: const Key('connect'),
                style: ButtonStyle(
                  minimumSize: WidgetStateProperty.all(const Size(130, 56)),
                ),
                onPressed: widget.starting ? null : _connect,
                child: Text(
                  widget.starting ? words.startingButton : words.connect,
                ),
              );
              if (space.maxWidth < 420 * scale) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _idField(words),
                    const SizedBox(height: 10),
                    button,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _idField(words)),
                  const SizedBox(width: 10),
                  button,
                ],
              );
            },
          ),
          if (widget.refusal != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  widget.refusal!,
                  key: const Key('refusal'),
                  style: Look.body.copyWith(
                    color: Look.heading,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          const SizedBox(height: 10),
          if (_nameOpen) ...[
            const SizedBox(height: 4),
            TextField(
              key: const Key('staff-name'),
              controller: _staffName,
              focusNode: _nameFocus,
              maxLength: 40,
              onSubmitted: (_) => _connect(),
              onChanged: (name) {
                widget.onStaffName(name.trim());
                if (_nameProblem != null) setState(() => _nameProblem = null);
              },
              decoration: InputDecoration(
                labelText: words.myName,
                counterText: '',
                labelStyle: Look.label,
                errorText: _nameProblem,
                errorMaxLines: 3,
              ),
            ),
            const SizedBox(height: 6),
          ],
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (!_nameOpen)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        words.theySee(_staffName.text.trim()),
                        key: const Key('they-see'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Look.label,
                      ),
                    ),
                    TextButton(
                      key: const Key('change-name'),
                      onPressed: () {
                        setState(() => _nameOpen = true);
                        _nameFocus.requestFocus();
                      },
                      child: Text(words.change),
                    ),
                  ],
                ),
              TextButton(
                key: const Key('password-first'),
                onPressed:
                    widget.starting ? null : () => _connect(password: true),
                child: Text(words.passwordInstead),
              ),
            ],
          ),
        ],
      );

  Widget _idField(Words words) => TextField(
        key: const Key('connect-id'),
        controller: _id,
        focusNode: _idFocus,
        autofocus: true,
        autocorrect: false,
        enableSuggestions: false,
        inputFormatters: [IDTextInputFormatter()],
        onChanged: (_) {
          if (_wrong) setState(() => _wrong = false);
        },
        onSubmitted: (_) => _connect(),
        style: const TextStyle(
          fontSize: 24,
          height: 1.25,
          letterSpacing: 0.5,
          fontWeight: FontWeight.w700,
          color: Look.heading,
        ),
        decoration: InputDecoration(
          hintText: words.idHint,
          hintStyle: const TextStyle(
            fontSize: 19,
            letterSpacing: 0,
            color: Look.muted,
            fontWeight: FontWeight.w400,
          ),
          errorText: _wrong ? words.notAnId : null,
          errorMaxLines: 3,
        ),
      );

  /// Small, because it is right as it is for most people.
  Widget _picture(Words words) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(words.picture, style: Look.label),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    _choice(Quality.smooth, words.smooth),
                    _choice(Quality.balanced, words.balanced),
                    _choice(Quality.sharp, words.sharp),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 4),
            // On a line of its own: beside the choices it reads like a fourth one.
            Text(
              key: const Key('quality-why'),
              switch (widget.quality) {
                Quality.smooth => words.smoothWhy,
                Quality.balanced => words.balancedWhy,
                Quality.sharp => words.sharpWhy,
              },
              style: Look.label,
            ),
          ],
        ),
      );

  Widget _choice(Quality quality, String name) {
    final on = widget.quality == quality;
    return Semantics(
      selected: on,
      child: TextButton(
        key: Key('quality-${quality.name}'),
        style: ButtonStyle(
          backgroundColor:
              WidgetStateProperty.all(on ? Look.tint : Colors.transparent),
          foregroundColor:
              WidgetStateProperty.all(on ? Look.blueHover : Look.muted),
          shape: WidgetStateProperty.all(const StadiumBorder()),
          padding: WidgetStateProperty.all(
            const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          ),
        ),
        onPressed: () => widget.onQuality(quality),
        child: Text(name),
      ),
    );
  }

  Widget _computer(Words words, RecentComputer computer) => Padding(
        key: Key('recent-${computer.id}'),
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            Dot(computer.online ? Look.green : Look.edge),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    computer.name.isEmpty
                        ? Look.grouped(computer.id)
                        : computer.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Look.body.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Look.heading,
                    ),
                  ),
                  Text(
                    [
                      if (computer.name.isNotEmpty) Look.grouped(computer.id),
                      computer.online ? words.online : words.notOnline,
                    ].join('  ·  '),
                    style: Look.small,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: widget.starting
                  ? null
                  : () => _withName(
                      () => _one(() => widget.onConnect(computer.id))),
              child: Text(words.connect),
            ),
            PopupMenuButton<VoidCallback>(
              key: Key('more-${computer.id}'),
              tooltip: words.more,
              icon: const Icon(Icons.more_vert, size: 20, color: Look.muted),
              onSelected: (action) => action(),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: () =>
                      _withName(() => _one(() => widget.onFiles(computer.id))),
                  child: Text(words.files),
                ),
                PopupMenuItem(
                  value: () => widget.onRemove(computer),
                  child: Text(words.remove),
                ),
              ],
            ),
          ],
        ),
      );
}

enum LinkAnswer { cancel, askThem, password }

/// Shown for every link, so that a web page can never start a connection by itself.
class AskToConnectView extends StatefulWidget {
  const AskToConnectView({
    super.key,
    required this.id,
    required this.name,
    required this.nameAllowed,
    required this.onAnswer,
  });

  final String id;

  /// The name used so far, or empty.
  final String name;
  final bool Function(String name) nameAllowed;
  final void Function(LinkAnswer answer, String name) onAnswer;

  @override
  State<AskToConnectView> createState() => _AskToConnectViewState();
}

class _AskToConnectViewState extends State<AskToConnectView> {
  late final _name = TextEditingController(text: widget.name);
  String? _problem;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _answer(LinkAnswer answer) {
    final words = Words.of(context);
    final name = _name.text.trim();
    setState(
      () => _problem = name.isEmpty
          ? words.nameFirst
          : widget.nameAllowed(name)
              ? null
              : words.nameNotAllowed,
    );
    if (_problem == null) widget.onAnswer(answer, name);
  }

  @override
  Widget build(BuildContext context) {
    final words = Words.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(words.askConnect(Look.grouped(widget.id)), style: Look.title),
        const SizedBox(height: 8),
        Text(words.askConnectMore),
        if (widget.name.isEmpty) ...[
          const SizedBox(height: 14),
          TextField(
            key: const Key('link-name'),
            controller: _name,
            maxLength: 40,
            decoration: InputDecoration(
              labelText: words.myName,
              counterText: '',
              errorText: _problem,
            ),
          ),
        ],
        const SizedBox(height: 16),
        ElevatedButton(
          key: const Key('ask-them'),
          onPressed: () => _answer(LinkAnswer.askThem),
          child: Text(words.askThem),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          key: const Key('use-password'),
          onPressed: () => _answer(LinkAnswer.password),
          child: Text(words.usePassword),
        ),
        TextButton(
          onPressed: () => widget.onAnswer(LinkAnswer.cancel, ''),
          child: Text(words.cancel),
        ),
      ],
    );
  }
}

/// Asked before a computer leaves the list.
class RemoveView extends StatelessWidget {
  const RemoveView({super.key, required this.name, required this.onAnswer});

  final String name;
  final ValueChanged<bool> onAnswer;

  @override
  Widget build(BuildContext context) {
    final words = Words.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(words.removeAsk(name), style: Look.title),
        const SizedBox(height: 8),
        Text(words.removeMore),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => onAnswer(false),
                child: Text(words.cancel),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton(
                key: const Key('remove'),
                onPressed: () => onAnswer(true),
                child: Text(words.remove),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
