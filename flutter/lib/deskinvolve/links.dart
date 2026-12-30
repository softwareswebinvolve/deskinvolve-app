/// Which computer a typed text, a link or a command line names. The same rules are checked
/// again in `src/policy.rs` before any connection is made.

/// The digits of an ID, or null for anything else (names, addresses, servers, options).
String? typedComputerId(String text) {
  final id = text.replaceAll(' ', '');
  return RegExp(r'^[0-9]{6,12}$').hasMatch(id) ? id : null;
}

/// `deskinvolve://123456789` or `deskinvolve://connect/123456789`, and nothing more.
String? linkComputerId(String link) {
  return RegExp(
    r'^deskinvolve://(?:connect/)?([0-9]{6,12})/?$',
  ).firstMatch(link)?.group(1);
}

/// A link, or `--connect <id>`; the portable Windows app puts `--noinstall` before that.
String? argumentsComputerId(List<String> args) {
  if (args.length == 1) return linkComputerId(args[0]);
  if (args.length == 3 && args[0] == '--noinstall') args = args.sublist(1);
  if (args.length == 2 && args[0] == '--connect') {
    return typedComputerId(args[1]);
  }
  return null;
}
