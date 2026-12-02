import 'dart:convert';

class ParsedSshHost {
  const ParsedSshHost({
    required this.alias,
    required this.hostName,
    required this.user,
    required this.port,
    this.identityFile = '',
  });

  final String alias;
  final String hostName;
  final String user;
  final int port;
  final String identityFile;

  String get connectionLine {
    final prefix = user.isEmpty ? '' : '$user@';
    return '$prefix$hostName:$port';
  }
}

/// Minimal parser for OpenSSH client configuration files. It understands
/// Host blocks with HostName, User, Port and IdentityFile, ignores wildcard
/// patterns and leaves every other directive untouched.
List<ParsedSshHost> parseSshConfig(String content) {
  final hosts = <ParsedSshHost>[];
  String? alias;
  String hostName = '';
  String user = '';
  int port = 22;
  String identityFile = '';

  void commit() {
    final currentAlias = alias;
    if (currentAlias == null) return;
    final address = hostName.isEmpty ? currentAlias : hostName;
    if (address.isEmpty) return;
    hosts.add(ParsedSshHost(
      alias: currentAlias,
      hostName: address,
      user: user,
      port: port,
      identityFile: identityFile,
    ));
  }

  for (final rawLine in const LineSplitter().convert(content)) {
    final line = rawLine.split('#').first.trim();
    if (line.isEmpty) continue;
    final tokens = _tokens(line);
    if (tokens.isEmpty) continue;
    final directive = tokens.first.toLowerCase();

    if (directive == 'host') {
      commit();
      alias = null;
      hostName = '';
      user = '';
      port = 22;
      identityFile = '';
      final candidates = tokens.skip(1).where((value) => !value.startsWith('!')).toList();
      final concrete = candidates.firstWhere(
        (value) => !value.contains('*') && !value.contains('?'),
        orElse: () => '',
      );
      alias = concrete.isEmpty ? null : concrete;
      continue;
    }
    if (directive == 'match') {
      commit();
      alias = null;
      continue;
    }
    if (alias == null || tokens.length < 2) continue;
    final value = tokens.sublist(1).join(' ').trim();
    switch (directive) {
      case 'hostname':
        hostName = value;
      case 'user':
        user = value;
      case 'port':
        port = int.tryParse(value) ?? 22;
      case 'identityfile':
        identityFile = value;
    }
  }
  commit();
  return hosts;
}

List<String> _tokens(String line) {
  final matches = RegExp(r'''"[^"]*"|'[^']*'|\S+''').allMatches(line);
  return matches.map((match) {
    var value = match.group(0) ?? '';
    if (value.length >= 2 &&
        ((value.startsWith('"') && value.endsWith('"')) ||
            (value.startsWith("'") && value.endsWith("'")))) {
      value = value.substring(1, value.length - 1);
    }
    return value;
  }).where((value) => value.isNotEmpty).toList();
}
