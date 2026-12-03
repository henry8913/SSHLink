import 'json_utils.dart';

enum SshKeyType {
  ed25519,
  rsa,
  ecdsa,
  imported;

  static SshKeyType parse(String? value) {
    return SshKeyType.values.firstWhere((e) => e.name == value, orElse: () => SshKeyType.imported);
  }

  String get label => switch (this) {
        SshKeyType.ed25519 => 'Ed25519',
        SshKeyType.rsa => 'RSA 4096',
        SshKeyType.ecdsa => 'ECDSA',
        SshKeyType.imported => 'Imported',
      };
}

/// Masks a fingerprint for lists: first four and last four characters.
String maskFingerprint(String fingerprint) {
  final prefix = fingerprint.startsWith('SHA256:') ? 'SHA256:' : '';
  final value = prefix.isEmpty ? fingerprint : fingerprint.substring(prefix.length);
  if (value.length <= 8) return fingerprint;
  return '$prefix${value.substring(0, 4)}…${value.substring(value.length - 4)}';
}

class SshKey {
  const SshKey({
    required this.id,
    required this.name,
    required this.type,
    required this.publicKey,
    required this.fingerprint,
    required this.createdAt,
    this.hasPassphrase = false,
    this.imported = false,
    this.comment = '',
  });

  final String id;
  final String name;
  final SshKeyType type;
  final String publicKey;
  final String fingerprint;
  final DateTime createdAt;
  final bool hasPassphrase;
  final bool imported;
  final String comment;

  /// Masked fingerprint for lists: first four and last four characters.
  /// The full value stays available in the key details and via the eye toggle.
  String get shortFingerprint => maskFingerprint(fingerprint);

  SshKey copyWith({
    String? name,
    SshKeyType? type,
    String? publicKey,
    String? fingerprint,
    bool? hasPassphrase,
    bool? imported,
    String? comment,
  }) {
    return SshKey(
      id: id,
      name: name ?? this.name,
      type: type ?? this.type,
      publicKey: publicKey ?? this.publicKey,
      fingerprint: fingerprint ?? this.fingerprint,
      createdAt: createdAt,
      hasPassphrase: hasPassphrase ?? this.hasPassphrase,
      imported: imported ?? this.imported,
      comment: comment ?? this.comment,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        'publicKey': publicKey,
        'fingerprint': fingerprint,
        'createdAt': createdAt.toIso8601String(),
        'hasPassphrase': hasPassphrase,
        'imported': imported,
        'comment': comment,
      };

  factory SshKey.fromJson(Map<String, dynamic> json) {
    return SshKey(
      id: asString(json['id']),
      name: asString(json['name']),
      type: SshKeyType.parse(json['type'] as String?),
      publicKey: asString(json['publicKey']),
      fingerprint: asString(json['fingerprint']),
      createdAt: asDate(json['createdAt']) ?? DateTime.now(),
      hasPassphrase: asBool(json['hasPassphrase']),
      imported: asBool(json['imported']),
      comment: asString(json['comment']),
    );
  }
}

class KnownHost {
  const KnownHost({
    required this.id,
    required this.host,
    required this.port,
    required this.keyType,
    required this.fingerprint,
    required this.addedAt,
  });

  final String id;
  final String host;
  final int port;
  final String keyType;
  final String fingerprint;
  final DateTime addedAt;

  String get endpoint => '$host:$port';

  Map<String, dynamic> toJson() => {
        'id': id,
        'host': host,
        'port': port,
        'keyType': keyType,
        'fingerprint': fingerprint,
        'addedAt': addedAt.toIso8601String(),
      };

  factory KnownHost.fromJson(Map<String, dynamic> json) {
    return KnownHost(
      id: asString(json['id']),
      host: asString(json['host']),
      port: asInt(json['port'], 22),
      keyType: asString(json['keyType']),
      fingerprint: asString(json['fingerprint']),
      addedAt: asDate(json['addedAt']) ?? DateTime.now(),
    );
  }
}
