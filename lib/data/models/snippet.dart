import 'json_utils.dart';

class Snippet {
  const Snippet({
    required this.id,
    required this.name,
    required this.command,
    required this.createdAt,
    this.description = '',
    this.tags = const [],
    this.favorite = false,
    this.updatedAt,
  });

  final String id;
  final String name;
  final String command;
  final String description;
  final List<String> tags;
  final bool favorite;
  final DateTime createdAt;
  final DateTime? updatedAt;

  Snippet copyWith({
    String? name,
    String? command,
    String? description,
    List<String>? tags,
    bool? favorite,
    DateTime? updatedAt,
  }) {
    return Snippet(
      id: id,
      name: name ?? this.name,
      command: command ?? this.command,
      description: description ?? this.description,
      tags: tags ?? this.tags,
      favorite: favorite ?? this.favorite,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Replaces {{host}}, {{username}}, {{hostname}}, {{port}} and {{env:KEY}}.
  String render({
    required String hostLabel,
    required String hostname,
    required String username,
    required int port,
    Map<String, String> environment = const {},
  }) {
    var result = command;
    result = result.replaceAll('{{host}}', hostLabel);
    result = result.replaceAll('{{hostname}}', hostname);
    result = result.replaceAll('{{username}}', username);
    result = result.replaceAll('{{port}}', port.toString());
    result = result.replaceAll('{{timestamp}}', DateTime.now().millisecondsSinceEpoch.toString());
    for (final entry in environment.entries) {
      result = result.replaceAll('{{env:${entry.key}}}', entry.value);
    }
    return result;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'command': command,
        'description': description,
        'tags': tags,
        'favorite': favorite,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt?.toIso8601String(),
      };

  factory Snippet.fromJson(Map<String, dynamic> json) {
    return Snippet(
      id: asString(json['id']),
      name: asString(json['name']),
      command: asString(json['command']),
      description: asString(json['description']),
      tags: asStringList(json['tags']),
      favorite: asBool(json['favorite']),
      createdAt: asDate(json['createdAt']) ?? DateTime.now(),
      updatedAt: asDate(json['updatedAt']),
    );
  }
}

class CommandHistoryEntry {
  const CommandHistoryEntry({
    required this.id,
    required this.command,
    required this.at,
    this.hostId,
    this.hostLabel = '',
    this.source = 'terminal',
  });

  final String id;
  final String command;
  final DateTime at;
  final String? hostId;
  final String hostLabel;
  final String source;

  Map<String, dynamic> toJson() => {
        'id': id,
        'command': command,
        'at': at.toIso8601String(),
        'hostId': hostId,
        'hostLabel': hostLabel,
        'source': source,
      };

  factory CommandHistoryEntry.fromJson(Map<String, dynamic> json) {
    return CommandHistoryEntry(
      id: asString(json['id']),
      command: asString(json['command']),
      at: asDate(json['at']) ?? DateTime.now(),
      hostId: json['hostId'] == null ? null : asString(json['hostId']),
      hostLabel: asString(json['hostLabel']),
      source: asString(json['source'], 'terminal'),
    );
  }
}
