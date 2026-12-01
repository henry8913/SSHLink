import 'json_utils.dart';

enum ForwardType {
  local,
  remote,
  dynamic;

  static ForwardType parse(String? value) {
    return ForwardType.values.firstWhere((e) => e.name == value, orElse: () => ForwardType.local);
  }

  String get label => switch (this) {
        ForwardType.local => 'Local',
        ForwardType.remote => 'Remote',
        ForwardType.dynamic => 'Dynamic',
      };

  String get signature => switch (this) {
        ForwardType.local => '-L  local → remote',
        ForwardType.remote => '-R  remote → local',
        ForwardType.dynamic => '-D  SOCKS5 proxy',
      };
}

class ForwardRule {
  const ForwardRule({
    required this.id,
    required this.name,
    required this.hostId,
    required this.type,
    this.bindHost = '127.0.0.1',
    this.bindPort = 8080,
    this.targetHost = '127.0.0.1',
    this.targetPort = 80,
    this.autoStart = false,
    this.createdAt,
  });

  final String id;
  final String name;
  final String hostId;
  final ForwardType type;
  final String bindHost;
  final int bindPort;
  final String targetHost;
  final int targetPort;
  final bool autoStart;
  final DateTime? createdAt;

  String get summary => switch (type) {
        ForwardType.local => '$bindHost:$bindPort  →  $targetHost:$targetPort',
        ForwardType.remote => '$targetHost:$targetPort  →  $bindHost:$bindPort',
        ForwardType.dynamic => 'SOCKS5 on $bindHost:$bindPort',
      };

  ForwardRule copyWith({
    String? name,
    String? hostId,
    ForwardType? type,
    String? bindHost,
    int? bindPort,
    String? targetHost,
    int? targetPort,
    bool? autoStart,
  }) {
    return ForwardRule(
      id: id,
      name: name ?? this.name,
      hostId: hostId ?? this.hostId,
      type: type ?? this.type,
      bindHost: bindHost ?? this.bindHost,
      bindPort: bindPort ?? this.bindPort,
      targetHost: targetHost ?? this.targetHost,
      targetPort: targetPort ?? this.targetPort,
      autoStart: autoStart ?? this.autoStart,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'hostId': hostId,
        'type': type.name,
        'bindHost': bindHost,
        'bindPort': bindPort,
        'targetHost': targetHost,
        'targetPort': targetPort,
        'autoStart': autoStart,
        'createdAt': createdAt?.toIso8601String(),
      };

  factory ForwardRule.fromJson(Map<String, dynamic> json) {
    return ForwardRule(
      id: asString(json['id']),
      name: asString(json['name']),
      hostId: asString(json['hostId']),
      type: ForwardType.parse(json['type'] as String?),
      bindHost: asString(json['bindHost'], '127.0.0.1'),
      bindPort: asInt(json['bindPort'], 8080),
      targetHost: asString(json['targetHost'], '127.0.0.1'),
      targetPort: asInt(json['targetPort'], 80),
      autoStart: asBool(json['autoStart']),
      createdAt: asDate(json['createdAt']),
    );
  }
}

/// Live state for a running forwarding rule.
class ForwardStatus {
  ForwardStatus({
    required this.ruleId,
    required this.type,
    required this.bindHost,
    required this.boundPort,
  });

  final String ruleId;
  final ForwardType type;
  final String bindHost;
  final int boundPort;
  int connections = 0;
  int bytes = 0;
  bool get isRunning => true;
}
