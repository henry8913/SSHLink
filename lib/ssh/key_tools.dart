import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart';
import 'package:dartssh2/dartssh2.dart';

import '../data/models/ssh_key.dart';

class GeneratedKey {
  const GeneratedKey({
    required this.type,
    required this.privateKeyPem,
    required this.publicKeyOpenSsh,
    required this.fingerprint,
    required this.comment,
  });

  final SshKeyType type;
  final String privateKeyPem;
  final String publicKeyOpenSsh;
  final String fingerprint;
  final String comment;
}

class ImportedKey {
  const ImportedKey({
    required this.type,
    required this.privateKeyPem,
    required this.publicKeyOpenSsh,
    required this.fingerprint,
    required this.encrypted,
    required this.name,
  });

  final SshKeyType type;
  final String privateKeyPem;
  final String publicKeyOpenSsh;
  final String fingerprint;
  final bool encrypted;
  final String name;
}

class KeyTools {
  const KeyTools._();

  /// Generates a new Ed25519 key pair in OpenSSH private key format.
  static Future<GeneratedKey> generateEd25519({String comment = 'sshlink'}) async {
    final algorithm = Ed25519();
    final keyPair = await algorithm.newKeyPair();
    final seed = await keyPair.extractPrivateKeyBytes();
    final publicKey = await keyPair.extractPublicKey();
    final publicBytes = Uint8List.fromList(publicKey.bytes);
    final privateBytes = Uint8List(64)
      ..setRange(0, 32, seed)
      ..setRange(32, 64, publicBytes);

    final publicBlob = _openSshBlob('ssh-ed25519', publicBytes);
    final privateSection = _privateSection(
      publicBytes: publicBytes,
      privateBytes: privateBytes,
      comment: comment,
    );

    final body = BytesBuilder();
    body.add(Uint8List.fromList(utf8.encode('openssh-key-v1\x00')));
    body.add(_sshString(utf8.encode('none')));
    body.add(_sshString(utf8.encode('none')));
    body.add(_sshString(const <int>[]));
    body.add(_uint32(1));
    body.add(_sshString(publicBlob));
    body.add(_sshString(privateSection));

    final pem = _pemEncode('OPENSSH PRIVATE KEY', body.takeBytes());
    final publicText = 'ssh-ed25519 ${base64.encode(publicBlob)} $comment';
    return GeneratedKey(
      type: SshKeyType.ed25519,
      privateKeyPem: pem,
      publicKeyOpenSsh: publicText,
      fingerprint: fingerprintForBlob(publicBlob),
      comment: comment,
    );
  }

  /// Parses a private key, optionally decrypting it with [passphrase].
  static ImportedKey inspect(String pem, {String? passphrase}) {
    final trimmed = pem.trim();
    if (!trimmed.contains('PRIVATE KEY')) {
      throw const FormatException('Paste an OpenSSH private key (it starts with "-----BEGIN OPENSSH PRIVATE KEY-----").');
    }
    late final List<SSHKeyPair> pairs;
    try {
      pairs = SSHKeyPair.fromPem(trimmed, passphrase);
    } catch (error) {
      if (SSHKeyPair.isEncryptedPem(trimmed) && (passphrase == null || passphrase.isEmpty)) {
        throw const FormatException('This key is encrypted. Enter its passphrase and try again.');
      }
      throw FormatException('Could not read this private key. Check the file and passphrase. ($error)');
    }
    if (pairs.isEmpty) {
      throw const FormatException('The private key contains no usable key pair.');
    }
    final pair = pairs.first;
    final publicBlob = pair.toPublicKey().encode();
    final name = pair.name;
    final type = switch (name) {
      'ssh-ed25519' => SshKeyType.ed25519,
      'ssh-rsa' => SshKeyType.rsa,
      _ => SshKeyType.ecdsa,
    };
    final comment = _commentFromPem(trimmed) ?? 'imported';
    return ImportedKey(
      type: type,
      privateKeyPem: trimmed,
      publicKeyOpenSsh: '$name ${base64.encode(publicBlob)} $comment',
      fingerprint: fingerprintForBlob(publicBlob),
      encrypted: SSHKeyPair.isEncryptedPem(trimmed),
      name: comment,
    );
  }

  /// SHA256:base64 fingerprint, the format shown by modern OpenSSH.
  static String fingerprintForBlob(List<int> blob) {
    final digest = sha256.convert(blob).bytes;
    final encoded = base64.encode(digest).replaceAll('=', '');
    return 'SHA256:$encoded';
  }

  static String? _commentFromPem(String pem) {
    final match = RegExp(r'-----END[^-]+-----').firstMatch(pem);
    if (match == null) return null;
    final tail = pem.substring(match.end).trim();
    if (tail.isEmpty) return null;
    return tail.split('\n').first.trim();
  }

  static Uint8List _openSshBlob(String type, List<int> publicBytes) {
    final builder = BytesBuilder();
    builder.add(_sshString(utf8.encode(type)));
    builder.add(_sshString(publicBytes));
    return builder.takeBytes();
  }

  static Uint8List _privateSection({
    required List<int> publicBytes,
    required List<int> privateBytes,
    required String comment,
  }) {
    final random = Random.secure();
    final check = random.nextInt(1 << 31);
    final builder = BytesBuilder();
    builder.add(_uint32(check));
    builder.add(_uint32(check));
    builder.add(_sshString(utf8.encode('ssh-ed25519')));
    builder.add(_sshString(publicBytes));
    builder.add(_sshString(privateBytes));
    builder.add(_sshString(utf8.encode(comment)));
    final unpadded = builder.takeBytes();
    final padLength = 8 - (unpadded.length % 8);
    final result = Uint8List(unpadded.length + padLength);
    result.setRange(0, unpadded.length, unpadded);
    for (var i = 0; i < padLength; i++) {
      result[unpadded.length + i] = i + 1;
    }
    return result;
  }

  static Uint8List _sshString(List<int> value) {
    final builder = BytesBuilder();
    builder.add(_uint32(value.length));
    builder.add(value);
    return builder.takeBytes();
  }

  static Uint8List _uint32(int value) {
    final data = ByteData(4)..setUint32(0, value);
    return data.buffer.asUint8List();
  }

  static String _pemEncode(String label, List<int> bytes) {
    final encoded = base64.encode(bytes);
    final buffer = StringBuffer('-----BEGIN $label-----\n');
    for (var i = 0; i < encoded.length; i += 70) {
      buffer.writeln(encoded.substring(i, min(i + 70, encoded.length)));
    }
    buffer.write('-----END $label-----');
    return buffer.toString();
  }
}
