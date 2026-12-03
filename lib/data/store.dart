import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../data/models/app_settings.dart';
import 'models/forward_rule.dart';
import 'models/host.dart';
import 'models/open_window.dart';
import 'models/snippet.dart';
import 'models/ssh_key.dart';
import 'vault.dart';

class AppData {
  AppData({
    List<Host>? hosts,
    List<HostGroup>? groups,
    List<SshKey>? keys,
    List<Snippet>? snippets,
    List<KnownHost>? knownHosts,
    List<ForwardRule>? forwards,
    List<CommandHistoryEntry>? history,
    List<OpenWindow>? openWindows,
    this.activeWindowId,
    this.activeHostId,
    AppSettings? settings,
  })  : hosts = hosts ?? <Host>[],
        groups = groups ?? <HostGroup>[],
        keys = keys ?? <SshKey>[],
        snippets = snippets ?? <Snippet>[],
        knownHosts = knownHosts ?? <KnownHost>[],
        forwards = forwards ?? <ForwardRule>[],
        history = history ?? <CommandHistoryEntry>[],
        openWindows = openWindows ?? <OpenWindow>[],
        settings = settings ?? const AppSettings();

  final List<Host> hosts;
  final List<HostGroup> groups;
  final List<SshKey> keys;
  final List<Snippet> snippets;
  final List<KnownHost> knownHosts;
  final List<ForwardRule> forwards;
  final List<CommandHistoryEntry> history;

  /// Every open tab, including multiple windows on the same host.
  final List<OpenWindow> openWindows;
  String? activeWindowId;
  String? activeHostId;
  AppSettings settings;

  /// Legacy view kept for code (and older builds) that only needs host ids.
  List<String> get openHostIds => [for (final window in openWindows) window.hostId];

  Map<String, dynamic> toJson() => {
        'hosts': hosts.map((e) => e.toJson()).toList(),
        'groups': groups.map((e) => e.toJson()).toList(),
        'keys': keys.map((e) => e.toJson()).toList(),
        'snippets': snippets.map((e) => e.toJson()).toList(),
        'knownHosts': knownHosts.map((e) => e.toJson()).toList(),
        'forwards': forwards.map((e) => e.toJson()).toList(),
        'history': history.map((e) => e.toJson()).toList(),
        'openWindows': openWindows.map((window) => window.toJson()).toList(),
        'openHostIds': openHostIds,
        'activeWindowId': activeWindowId,
        'activeHostId': activeHostId,
        'settings': settings.toJson(),
      };

  static List<OpenWindow> _parseWindows(Map<String, dynamic> json) {
    if (json['openWindows'] is List) {
      return (json['openWindows'] as List)
          .whereType<Map>()
          .map((raw) => OpenWindow.fromJson(raw.map((key, value) => MapEntry(key.toString(), value))))
          .where((window) => window.hostId.isNotEmpty)
          .toList();
    }
    // Migrate the single-tab-per-host format from previous versions.
    final legacy = json['openHostIds'] is List ? (json['openHostIds'] as List).whereType<String>().toList() : <String>[];
    return [
      for (var index = 0; index < legacy.length; index++)
        OpenWindow(
          windowId: 'legacy_${index}_${legacy[index]}',
          hostId: legacy[index],
          shell: index == 0 ? 'sshlink' : 'sshlink-${index + 1}',
          isDemo: legacy[index] == 'demo',
        ),
    ];
  }

  factory AppData.fromJson(Map<String, dynamic> json) {
    List<T> parseList<T>(dynamic raw, T Function(Map<String, dynamic>) decode) {
      if (raw is! List) return <T>[];
      return raw.whereType<Map>().map((e) => decode(e.map((k, v) => MapEntry(k.toString(), v)))).toList();
    }

    return AppData(
      hosts: parseList(json['hosts'], Host.fromJson),
      groups: parseList(json['groups'], HostGroup.fromJson),
      keys: parseList(json['keys'], SshKey.fromJson),
      snippets: parseList(json['snippets'], Snippet.fromJson),
      knownHosts: parseList(json['knownHosts'], KnownHost.fromJson),
      forwards: parseList(json['forwards'], ForwardRule.fromJson),
      history: parseList(json['history'], CommandHistoryEntry.fromJson),
      openWindows: _parseWindows(json),
      activeWindowId: json['activeWindowId'] is String ? json['activeWindowId'] as String : null,
      activeHostId: json['activeHostId'] is String ? json['activeHostId'] as String : null,
      settings: json['settings'] is Map
          ? AppSettings.fromJson((json['settings'] as Map).map((k, v) => MapEntry(k.toString(), v)))
          : const AppSettings(),
    );
  }
}

/// File-backed, versioned local store. No account, no cloud.
class LocalStore {
  LocalStore(this.directory, this.vault);

  final Directory directory;
  final SecretVault vault;

  int schemaVersion = 1;
  bool persistenceEnabled = true;

  File get _file => File('${directory.path}/sshlink.json');
  File get _backupFile => File('${directory.path}/sshlink.backup.json');

  static Future<LocalStore> open() async {
    final support = await getApplicationSupportDirectory();
    final directory = Directory('${support.path}/sshlink');
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    final vault = SecretVault(supportDirectory: directory);
    await vault.init();
    return LocalStore(directory, vault);
  }

  Future<AppData> load() async {
    await vault.init();
    if (vault.loadFailed) {
      throw StateError(vault.loadError ?? 'The encrypted vault could not be unlocked.');
    }
    if (!await _file.exists()) return AppData();
    try {
      final raw = await _file.readAsString();
      if (raw.trim().isEmpty) return AppData();
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return AppData();
      schemaVersion = decoded['schemaVersion'] is int ? decoded['schemaVersion'] as int : 1;
      final data = decoded['data'];
      if (data is! Map<String, dynamic>) return AppData();
      return AppData.fromJson(data);
    } catch (_) {
      // Fall back to the last good snapshot when the main file is damaged.
      try {
        if (await _backupFile.exists()) {
          final decoded = jsonDecode(await _backupFile.readAsString());
          if (decoded is Map<String, dynamic> && decoded['data'] is Map<String, dynamic>) {
            return AppData.fromJson(decoded['data'] as Map<String, dynamic>);
          }
        }
      } catch (_) {
        // Ignore and start clean.
      }
      return AppData();
    }
  }

  Future<void> save(AppData data) async {
    if (!persistenceEnabled) return;
    final payload = jsonEncode({
      'schemaVersion': schemaVersion,
      'savedAt': DateTime.now().toIso8601String(),
      'app': 'SSHLink',
      'data': data.toJson(),
    });
    final tmp = File('${_file.path}.tmp');
    await tmp.writeAsString(payload, flush: true);
    if (await _file.exists()) {
      try {
        await _file.copy(_backupFile.path);
      } catch (_) {
        // A failed backup must not block the save.
      }
    }
    try {
      await tmp.rename(_file.path);
    } on FileSystemException {
      // Windows does not replace an existing target on rename.
      if (await _file.exists()) await _file.delete();
      await tmp.rename(_file.path);
    }
  }

  Future<String> exportData({required bool includeSecrets}) async {
    final data = await load();
    final map = <String, dynamic>{
      'format': 'sshlink-export',
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'data': data.toJson(),
    };
    if (includeSecrets) {
      map['secrets'] = vault.snapshot();
    }
    return const JsonEncoder.withIndent('  ').convert(map);
  }

  Future<AppData> importData(String raw, {bool includeSecrets = false}) async {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Not a SSHLink export');
    }
    final data = decoded['data'];
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Missing data section');
    }
    if (includeSecrets && decoded['secrets'] is Map) {
      final secrets = (decoded['secrets'] as Map).map((k, v) => MapEntry(k.toString(), v.toString()));
      for (final entry in secrets.entries) {
        await vault.put(entry.key, entry.value);
      }
    }
    final parsed = AppData.fromJson(data);
    await save(parsed);
    return parsed;
  }

  Future<void> wipe() async {
    if (await _file.exists()) await _file.delete();
    if (await _backupFile.exists()) await _backupFile.delete();
    await vault.clear();
  }

  Future<String> get dataPath => Future.value(_file.path);
}

class SecretKeys {
  const SecretKeys._();

  static String hostPassword(String hostId) => 'host:$hostId:password';
  static String keyPrivate(String keyId) => 'key:$keyId:private';
  static String keyPassphrase(String keyId) => 'key:$keyId:passphrase';
  static String hostSudoPassword(String hostId) => 'host:$hostId:sudo';
  static const aiApiKey = 'ai:apiKey';
  static const appLockPin = 'app:lockPin';
}
