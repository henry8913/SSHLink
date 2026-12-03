import 'json_utils.dart';

enum HostAuthType {
  password,
  key;

  static HostAuthType parse(String? value) {
    return HostAuthType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => HostAuthType.password,
    );
  }

  String get label => switch (this) {
        HostAuthType.password => 'Password',
        HostAuthType.key => 'SSH key',
      };
}

const hostColorCount = 8;
const hostIconKeys = <String>[
  'server',
  'terminal',
  'cloud',
  'database',
  'code',
  'globe',
  'cpu',
  'box',
];

class Host {
  const Host({
    required this.id,
    required this.label,
    required this.address,
    this.port = 22,
    this.username = '',
    this.groupId,
    this.tags = const [],
    this.colorIndex = 0,
    this.iconKey = 'server',
    this.favorite = false,
    this.authType = HostAuthType.password,
    this.keyId,
    this.savePassword = true,
    this.startupCommand = '',
    this.environment = const {},
    this.terminalPaletteId,
    this.fontSize,
    this.notes = '',
    this.createdAt,
    this.updatedAt,
    this.lastConnectedAt,
    this.keepAliveSeconds = 30,
    this.legacyForwardAgent = false,
    this.jumpHostId,
    this.detectedUsername = '',
    this.detectedHostname = '',
    this.detectedLocalIp = '',
    this.detectedPublicIp = '',
    this.detectedAt,
  });

  final String id;
  final String label;
  final String address;
  final int port;
  final String username;
  final String? groupId;
  final List<String> tags;
  final int colorIndex;
  final String iconKey;
  final bool favorite;
  final HostAuthType authType;
  final String? keyId;
  final bool savePassword;
  final String startupCommand;
  final Map<String, String> environment;
  final String? terminalPaletteId;
  final int? fontSize;
  final String notes;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? lastConnectedAt;
  final int keepAliveSeconds;
  final bool legacyForwardAgent;

  /// Optional SSHLink host used as a jump box (ProxyJump).
  final String? jumpHostId;
  final String detectedUsername;
  final String detectedHostname;
  final String detectedLocalIp;
  final String detectedPublicIp;
  final DateTime? detectedAt;

  String get displayName => label.trim().isEmpty ? address : label;

  String get userAtHost => username.isEmpty ? address : '$username@$address';

  String get endpoint => port == 22 ? address : '$address:$port';

  String get connectionLine {
    final user = username.isEmpty ? '' : '$username@';
    return '$user$address:$port';
  }

  String get bestConnectionLine {
    final effectiveUser = detectedUsername.isNotEmpty ? detectedUsername : username;
    final effectiveHost = detectedPublicIp.isNotEmpty ? detectedPublicIp : address;
    final user = effectiveUser.isEmpty ? '' : '$effectiveUser@';
    return '$user$effectiveHost:$port';
  }

  bool get hasDetectedInfo =>
      detectedUsername.isNotEmpty ||
      detectedHostname.isNotEmpty ||
      detectedLocalIp.isNotEmpty ||
      detectedPublicIp.isNotEmpty;

  bool get isReady => address.trim().isNotEmpty;

  Host copyWith({
    String? id,
    String? label,
    String? address,
    int? port,
    String? username,
    String? groupId,
    bool clearGroup = false,
    List<String>? tags,
    int? colorIndex,
    String? iconKey,
    bool? favorite,
    HostAuthType? authType,
    String? keyId,
    bool clearKey = false,
    bool? savePassword,
    String? startupCommand,
    Map<String, String>? environment,
    String? terminalPaletteId,
    bool clearPalette = false,
    int? fontSize,
    bool clearFontSize = false,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? lastConnectedAt,
    int? keepAliveSeconds,
    bool? legacyForwardAgent,
    String? jumpHostId,
    bool clearJumpHost = false,
    String? detectedUsername,
    String? detectedHostname,
    String? detectedLocalIp,
    String? detectedPublicIp,
    DateTime? detectedAt,
  }) {
    return Host(
      id: id ?? this.id,
      label: label ?? this.label,
      address: address ?? this.address,
      port: port ?? this.port,
      username: username ?? this.username,
      groupId: clearGroup ? null : (groupId ?? this.groupId),
      tags: tags ?? this.tags,
      colorIndex: colorIndex ?? this.colorIndex,
      iconKey: iconKey ?? this.iconKey,
      favorite: favorite ?? this.favorite,
      authType: authType ?? this.authType,
      keyId: clearKey ? null : (keyId ?? this.keyId),
      savePassword: savePassword ?? this.savePassword,
      startupCommand: startupCommand ?? this.startupCommand,
      environment: environment ?? this.environment,
      terminalPaletteId: clearPalette ? null : (terminalPaletteId ?? this.terminalPaletteId),
      fontSize: clearFontSize ? null : (fontSize ?? this.fontSize),
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      lastConnectedAt: lastConnectedAt ?? this.lastConnectedAt,
      keepAliveSeconds: keepAliveSeconds ?? this.keepAliveSeconds,
      legacyForwardAgent: legacyForwardAgent ?? this.legacyForwardAgent,
      jumpHostId: clearJumpHost ? null : (jumpHostId ?? this.jumpHostId),
      detectedUsername: detectedUsername ?? this.detectedUsername,
      detectedHostname: detectedHostname ?? this.detectedHostname,
      detectedLocalIp: detectedLocalIp ?? this.detectedLocalIp,
      detectedPublicIp: detectedPublicIp ?? this.detectedPublicIp,
      detectedAt: detectedAt ?? this.detectedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'address': address,
        'port': port,
        'username': username,
        'groupId': groupId,
        'tags': tags,
        'colorIndex': colorIndex,
        'iconKey': iconKey,
        'favorite': favorite,
        'authType': authType.name,
        'keyId': keyId,
        'savePassword': savePassword,
        'startupCommand': startupCommand,
        'environment': environment,
        'terminalPaletteId': terminalPaletteId,
        'fontSize': fontSize,
        'notes': notes,
        'createdAt': createdAt?.toIso8601String(),
        'updatedAt': updatedAt?.toIso8601String(),
        'lastConnectedAt': lastConnectedAt?.toIso8601String(),
        'keepAliveSeconds': keepAliveSeconds,
        'forwardAgent': legacyForwardAgent,
        'jumpHostId': jumpHostId,
        'detectedUsername': detectedUsername,
        'detectedHostname': detectedHostname,
        'detectedLocalIp': detectedLocalIp,
        'detectedPublicIp': detectedPublicIp,
        'detectedAt': detectedAt?.toIso8601String(),
      };

  factory Host.fromJson(Map<String, dynamic> json) {
    return Host(
      id: asString(json['id']),
      label: asString(json['label']),
      address: asString(json['address']),
      port: asInt(json['port'], 22),
      username: asString(json['username']),
      groupId: json['groupId'] == null ? null : asString(json['groupId']),
      tags: asStringList(json['tags']),
      colorIndex: asInt(json['colorIndex']) % hostColorCount,
      iconKey: hostIconKeys.contains(json['iconKey']) ? asString(json['iconKey']) : 'server',
      favorite: asBool(json['favorite']),
      authType: HostAuthType.parse(json['authType'] as String?),
      keyId: json['keyId'] == null ? null : asString(json['keyId']),
      savePassword: asBool(json['savePassword'], true),
      startupCommand: asString(json['startupCommand']),
      environment: asStringMap(json['environment']),
      terminalPaletteId: json['terminalPaletteId'] == null ? null : asString(json['terminalPaletteId']),
      fontSize: json['fontSize'] == null ? null : asInt(json['fontSize']),
      notes: asString(json['notes']),
      createdAt: asDate(json['createdAt']),
      updatedAt: asDate(json['updatedAt']),
      lastConnectedAt: asDate(json['lastConnectedAt']),
      keepAliveSeconds: asInt(json['keepAliveSeconds'], 30),
      legacyForwardAgent: asBool(json['forwardAgent']),
      jumpHostId: json['jumpHostId'] == null ? null : asString(json['jumpHostId']),
      detectedUsername: asString(json['detectedUsername']),
      detectedHostname: asString(json['detectedHostname']),
      detectedLocalIp: asString(json['detectedLocalIp']),
      detectedPublicIp: asString(json['detectedPublicIp']),
      detectedAt: asDate(json['detectedAt']),
    );
  }

  static Host newDraft({int colorIndex = 0}) {
    final now = DateTime.now();
    return Host(
      id: '',
      label: '',
      address: '',
      port: 22,
      createdAt: now,
      updatedAt: now,
      colorIndex: colorIndex,
    );
  }
}

class HostGroup {
  const HostGroup({
    required this.id,
    required this.name,
    this.colorIndex = 0,
    this.order = 0,
  });

  final String id;
  final String name;
  final int colorIndex;
  final int order;

  HostGroup copyWith({String? id, String? name, int? colorIndex, int? order}) {
    return HostGroup(
      id: id ?? this.id,
      name: name ?? this.name,
      colorIndex: colorIndex ?? this.colorIndex,
      order: order ?? this.order,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'colorIndex': colorIndex,
        'order': order,
      };

  factory HostGroup.fromJson(Map<String, dynamic> json) {
    return HostGroup(
      id: asString(json['id']),
      name: asString(json['name']),
      colorIndex: asInt(json['colorIndex']) % hostColorCount,
      order: asInt(json['order']),
    );
  }
}
