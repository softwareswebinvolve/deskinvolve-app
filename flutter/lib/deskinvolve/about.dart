import 'dart:io';

import 'package:flutter/material.dart';

import 'look.dart';
import 'words.dart';

/// Facts compiled into the app (`deskinvolve-info` in `src/flutter_ffi.rs`).
class AppInfo {
  const AppInfo({
    required this.name,
    required this.version,
    required this.basedOn,
    required this.website,
    required this.source,
  });

  AppInfo.fromJson(Map<String, dynamic> json)
      : name = json['name'],
        version = json['version'],
        basedOn = json['basedOn'],
        website = json['website'],
        source = json['source'];

  final String name;
  final String version;
  final String basedOn;
  final String website;

  /// The exact commit this app was built from.
  final String source;

  /// What the Flutter part was built from, when the build says so. Packaging looks for it.
  static const windowCommit = String.fromEnvironment('DESKINVOLVE_COMMIT');

  /// The two parts of the app must come from the same source.
  String get mixed => mixedWith(windowCommit);
  String mixedWith(String commit) =>
      source.endsWith('/$commit') || commit.isEmpty ? '' : ' (window: $commit)';

  /// The licence texts of everything inside the app. Every release has them: in the Mac app under
  /// Resources, on Windows beside the program. Null in a build made without them.
  static Uri? otherLicences({String? program, bool? mac}) {
    final folder = File(program ?? Platform.resolvedExecutable).parent;
    final file = File.fromUri(
      folder.uri.resolve(
        '${mac ?? Platform.isMacOS ? '../Resources/' : ''}THIRD-PARTY-LICENCES.txt',
      ),
    );
    return file.existsSync() ? file.uri : null;
  }

  /// Goes out with the source code, next to every version.
  String get licence => '${source.replaceFirst('/tree/', '/blob/')}/LICENCE';
}

class AboutView extends StatelessWidget {
  const AboutView({
    super.key,
    required this.info,
    required this.open,
    this.otherLicences,
  });

  final AppInfo info;
  final void Function(String url) open;

  /// See [AppInfo.otherLicences].
  final Uri? otherLicences;

  @override
  Widget build(BuildContext context) {
    final words = Words.of(context);
    // The words, not the edges of the buttons, line up with the text above.
    Widget link(String label, String url) => Transform.translate(
          offset: const Offset(-6, 0),
          child: TextButton(
            style: ButtonStyle(
              padding: WidgetStateProperty.all(
                const EdgeInsets.symmetric(horizontal: 6),
              ),
            ),
            onPressed: () => open(url),
            child: Text(label),
          ),
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Logo(),
        const SizedBox(height: 14),
        SelectableText(
          '${words.version} ${info.version}${info.mixed}',
          style: Look.title.copyWith(fontSize: 15),
        ),
        const SizedBox(height: 4),
        SelectableText(words.callUs),
        const SizedBox(height: 10),
        link(words.website, info.website),
        link(words.source, info.source),
        link(words.readLicence, info.licence),
        if (otherLicences != null)
          link(words.otherLicences, otherLicences.toString()),
        const SizedBox(height: 10),
        Text(
          '${words.licence} ${words.basedOn(info.basedOn)}\n'
          'Copyright © Webinvolve (changes)\n'
          'Copyright © Purslane Tech Pte. Ltd. and the RustDesk contributors',
          style: Look.small,
        ),
      ],
    );
  }
}
