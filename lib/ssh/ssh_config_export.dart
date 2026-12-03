import '../data/models/host.dart';

/// Builds an OpenSSH client config from the saved hosts so users can take
/// their setup to any other terminal, with no lock-in.
String exportSshConfig(Iterable<Host> hosts) {
  final buffer = StringBuffer()
    ..writeln('# SSHLink export')
    ..writeln('# ${DateTime.now().toIso8601String()}')
    ..writeln();

  final used = <String>{};
  final aliases = <String, String>{};
  for (final host in hosts) {
    final base = (host.label.trim().isEmpty ? host.address : host.label.trim())
        .replaceAll(RegExp(r'\s+'), '-');
    var alias = base;
    var counter = 2;
    while (!used.add(alias)) {
      alias = '$base-$counter';
      counter++;
    }
    aliases[host.id] = alias;
  }

  for (final host in hosts) {
    final alias = aliases[host.id]!;
    buffer.writeln('Host $alias');
    buffer.writeln('    HostName ${host.address.trim()}');
    if (host.username.trim().isNotEmpty) {
      buffer.writeln('    User ${host.username.trim()}');
    }
    if (host.port != 22) {
      buffer.writeln('    Port ${host.port}');
    }
    if (host.keepAliveSeconds > 0) {
      buffer.writeln('    ServerAliveInterval ${host.keepAliveSeconds}');
    }
    final jump = host.jumpHostId == null ? null : aliases[host.jumpHostId!];
    if (jump != null) {
      buffer.writeln('    ProxyJump $jump');
    }
    if (host.detectedUsername.isNotEmpty && host.username.trim().isEmpty) {
      buffer.writeln('    # detected user: ${host.detectedUsername}');
    }
    if (host.notes.trim().isNotEmpty) {
      buffer.writeln('    # ${host.notes.replaceAll('\n', ' ')}');
    }
    buffer.writeln();
  }
  return buffer.toString();
}
