/// Returns true when the tail of terminal output looks like a password,
/// passphrase, PIN or passcode prompt. Used to keep hidden input out of the
/// command history.
bool looksLikePasswordPrompt(String output) {
  final clean = output.replaceAll(RegExp(r'\x1B\[[0-?]*[ -/]*[@-~]'), '');
  return RegExp(
    r'(?:password|passphrase|passcode|\bpin\b)\b[^\n:]{0,80}:\s*$',
    caseSensitive: false,
  ).hasMatch(clean);
}
