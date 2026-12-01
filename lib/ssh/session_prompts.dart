import '../data/models/host.dart';
import '../data/models/ssh_key.dart';

class HostKeyPromptData {
  const HostKeyPromptData({
    required this.host,
    required this.port,
    required this.keyType,
    required this.fingerprint,
    this.previousFingerprint,
    this.changed = false,
  });

  final String host;
  final int port;
  final String keyType;
  final String fingerprint;
  final String? previousFingerprint;
  final bool changed;
}

class HostKeyDecision {
  const HostKeyDecision({required this.accept, this.remember = true});
  const HostKeyDecision.reject() : accept = false, remember = false;

  final bool accept;
  final bool remember;
}

class PasswordPromptData {
  const PasswordPromptData({
    required this.host,
    required this.username,
    required this.purpose,
    this.keyName,
  });

  final String host;
  final String username;
  final PasswordPurpose purpose;
  final String? keyName;

  String get title => switch (purpose) {
        PasswordPurpose.password => 'Password required',
        PasswordPurpose.keyPassphrase => 'Unlock SSH key',
        PasswordPurpose.keyboardInteractive => 'Authentication',
      };

  String get description => switch (purpose) {
        PasswordPurpose.password => 'Enter the password for $username@$host.',
        PasswordPurpose.keyPassphrase => 'Enter the passphrase for "$keyName".',
        PasswordPurpose.keyboardInteractive => '$username@$host requested additional credentials.',
      };
}

enum PasswordPurpose { password, keyPassphrase, keyboardInteractive }

class SessionPrompts {
  const SessionPrompts._();

  /// Installed by the UI layer at startup.
  static Future<HostKeyDecision> Function(HostKeyPromptData data)? hostKeyHandler;
  static Future<String?> Function(PasswordPromptData data)? passwordHandler;
  static Future<String?> Function(Host host)? keyUnlockHandler;
  static Future<String?> Function(SshKey key)? keyPassphraseHandler;

  static Future<HostKeyDecision> verifyHostKey(HostKeyPromptData data) async {
    final handler = hostKeyHandler;
    if (handler == null) return const HostKeyDecision.reject();
    return handler(data);
  }

  static Future<String?> requestPassword(PasswordPromptData data) async {
    final handler = passwordHandler;
    if (handler == null) return null;
    return handler(data);
  }

  static Future<String?> requestKeyPassphrase(SshKey key) async {
    final handler = keyPassphraseHandler;
    if (handler == null) return null;
    return handler(key);
  }
}
