import 'package:flutter/material.dart';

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
    required this.hindi,
    required this.updateReady,
    required this.needsPermission,
    required this.onConnect,
    required this.onFiles,
    required this.onRemove,
    required this.onQuality,
    required this.onStaffName,
    required this.nameAllowed,
    required this.onLanguage,
    required this.onFixPermission,
    required this.onAbout,
    required this.onUpdate,
  });

  final List<RecentComputer> recent;
  final Quality quality;
  final String staffName;
  final bool hindi;
  final bool updateReady;
  final bool needsPermission;

  /// Always called with a checked, digits-only ID.
  final void Function(String id) onConnect;
  final void Function(String id) onFiles;

  /// Asks before it removes anything.
  final void Function(RecentComputer computer) onRemove;
  final ValueChanged<Quality> onQuality;
  final ValueChanged<String> onStaffName;

  /// The other computer refuses some names; better to say so here.
  final bool Function(String name) nameAllowed;
  final ValueChanged<bool> onLanguage;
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
  var _wrong = false;
  String? _nameProblem;

  @override
  void dispose() {
    _id.dispose();
    _staffName.dispose();
    _nameFocus.dispose();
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
    setState(() => _nameProblem = problem);
    if (problem == null) {
      go();
    } else {
      _nameFocus.requestFocus();
    }
  }

  void _connect() {
    final id = typedComputerId(_id.text);
    setState(() => _wrong = id == null);
    if (id != null) _withName(() => widget.onConnect(id));
  }

  @override
  Widget build(BuildContext context) {
    final words = Words.of(context);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Logo(),
                  LanguageSwitch(
                    hindi: widget.hindi,
                    onChanged: widget.onLanguage,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (widget.updateReady)
                _notice(words.update, words.download, widget.onUpdate),
              if (widget.needsPermission)
                _notice(words.macKeysWhy, words.showMe, widget.onFixPermission),
              Panel(child: _connectPanel(words)),
              const SizedBox(height: 16),
              Text(words.recent, style: Look.title.copyWith(fontSize: 16)),
              const SizedBox(height: 8),
              Expanded(
                child: widget.recent.isEmpty
                    ? Text(words.noRecent, style: Look.small)
                    : ListView.builder(
                        itemCount: widget.recent.length,
                        itemBuilder: (_, i) =>
                            _computer(words, widget.recent[i]),
                      ),
              ),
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
          color: Look.amberTint,
          child: Row(
            children: [
              Expanded(
                child: Text(text,
                    style: Look.body.copyWith(color: Look.amberText)),
              ),
              TextButton(onPressed: onPressed, child: Text(button)),
            ],
          ),
        ),
      );

  Widget _connectPanel(Words words) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(words.connectTitle, style: Look.title),
          Text(words.howItWorks, style: Look.label),
          const SizedBox(height: 12),
          TextField(
            key: const Key('staff-name'),
            controller: _staffName,
            focusNode: _nameFocus,
            autofocus: widget.staffName.isEmpty,
            maxLength: 40,
            onChanged: (name) {
              widget.onStaffName(name.trim());
              if (_nameProblem != null) setState(() => _nameProblem = null);
            },
            decoration: InputDecoration(
              labelText: words.myName,
              counterText: '',
              labelStyle: Look.label,
              errorText: _nameProblem,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  key: const Key('connect-id'),
                  controller: _id,
                  autofocus: widget.staffName.isNotEmpty,
                  autocorrect: false,
                  enableSuggestions: false,
                  onSubmitted: (_) => _connect(),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: Look.heading,
                  ),
                  decoration: InputDecoration(
                    hintText: words.idHint,
                    hintStyle: const TextStyle(
                      fontSize: 15,
                      color: Look.muted,
                      fontWeight: FontWeight.w400,
                    ),
                    errorText: _wrong ? words.notAnId : null,
                    errorMaxLines: 2,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton(
                key: const Key('connect'),
                onPressed: _connect,
                child: Text(words.connect),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _choice(Quality.smooth, words.smooth, words.smoothWhy),
              const SizedBox(width: 8),
              _choice(Quality.balanced, words.balanced, words.balancedWhy),
              const SizedBox(width: 8),
              _choice(Quality.sharp, words.sharp, words.sharpWhy),
            ],
          ),
        ],
      );

  Widget _choice(Quality quality, String name, String why) {
    final on = widget.quality == quality;
    return Expanded(
      child: Semantics(
        button: true,
        selected: on,
        child: InkWell(
          key: Key('quality-${quality.name}'),
          borderRadius: BorderRadius.circular(10),
          onTap: () => widget.onQuality(quality),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: on ? Look.tint : Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: on ? Look.blue : Look.line,
                width: on ? 2 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: Look.body.copyWith(
                    fontWeight: FontWeight.w700,
                    color: on ? Look.blueHover : Look.heading,
                  ),
                ),
                Text(
                  why,
                  style: Look.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _computer(Words words, RecentComputer computer) => Container(
        key: Key('recent-${computer.id}'),
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Look.line)),
        ),
        child: Row(
          children: [
            Tooltip(
              message: computer.online ? words.online : words.notOnline,
              child: Dot(computer.online ? Look.green : Look.line),
            ),
            const SizedBox(width: 12),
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
                      fontWeight: FontWeight.w600,
                      color: Look.heading,
                    ),
                  ),
                  if (computer.name.isNotEmpty)
                    Text(Look.grouped(computer.id), style: Look.small),
                ],
              ),
            ),
            TextButton(
              onPressed: () => _withName(() => widget.onFiles(computer.id)),
              child: Text(words.files),
            ),
            const SizedBox(width: 4),
            OutlinedButton(
              onPressed: () => _withName(() => widget.onConnect(computer.id)),
              child: Text(words.connect),
            ),
            const SizedBox(width: 20),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: Look.muted),
              onPressed: () => widget.onRemove(computer),
              child: Text(words.remove),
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
