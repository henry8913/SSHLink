import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:cryptography/cryptography.dart';
import 'package:uuid/uuid.dart';

import 'models/app_settings.dart';
import 'models/forward_rule.dart';
import 'models/host.dart';
import 'models/open_window.dart';
import 'models/snippet.dart';
import 'models/ssh_key.dart';
import 'starter_commands.dart';
import '../core/fonts/font_catalog.dart';
import '../core/pro/pro_config.dart';
import '../core/theme/terminal_themes.dart';
import 'store.dart';
import 'vault.dart';

const _uuid = Uuid();

class AppState extends ChangeNotifier {
  AppState({required this.store});

  final LocalStore store;
  SecretVault get vault => store.vault;

  AppData _data = AppData();
  bool _ready = false;
  bool _busy = false;
  bool pendingDemo = false;
  String? _lastError;
  Future<void> _saveQueue = Future<void>.value();

  bool get isReady => _ready;
  bool get isBusy => _busy;
  String? get lastError => _lastError;
  AppSettings get settings => _data.settings;
  List<Host> get hosts => List.unmodifiable(_data.hosts);
  List<HostGroup> get groups => List.unmodifiable(List<HostGroup>.from(_data.groups)..sort((a, b) => a.order.compareTo(b.order)));
  List<SshKey> get keys => List.unmodifiable(_data.keys);
  List<Snippet> get snippets => List.unmodifiable(_data.snippets);
  List<KnownHost> get knownHosts => List.unmodifiable(_data.knownHosts);
  List<ForwardRule> get forwards => List.unmodifiable(_data.forwards);
  List<CommandHistoryEntry> get history => List.unmodifiable(_data.history);
  List<OpenWindow> get openWindows => List.unmodifiable(_data.openWindows);
  List<String> get openHostIds => List.unmodifiable(_data.openHostIds);
  String? get activeWindowId => _data.activeWindowId;
  String? get activeHostId => _data.activeHostId;

  bool get hasAnyHosts => _data.hosts.isNotEmpty;
  bool get onboardingComplete => _data.settings.onboardingComplete;

  Host? hostById(String? id) {
    if (id == null) return null;
    for (final host in _data.hosts) {
      if (host.id == id) return host;
    }
    return null;
  }

  HostGroup? groupById(String? id) {
    if (id == null) return null;
    for (final group in _data.groups) {
      if (group.id == id) return group;
    }
    return null;
  }

  SshKey? keyById(String? id) {
    if (id == null) return null;
    for (final key in _data.keys) {
      if (key.id == id) return key;
    }
    return null;
  }

  Snippet? snippetById(String id) {
    for (final snippet in _data.snippets) {
      if (snippet.id == id) return snippet;
    }
    return null;
  }

  ForwardRule? forwardById(String id) {
    for (final rule in _data.forwards) {
      if (rule.id == id) return rule;
    }
    return null;
  }

  List<Host> get favoriteHosts => _data.hosts.where((h) => h.favorite).toList()
    ..sort((a, b) => a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()));

  List<Host> hostsInGroup(String? groupId) {
    final list = _data.hosts.where((h) => h.groupId == groupId).toList();
    list.sort((a, b) {
      if (a.favorite != b.favorite) return a.favorite ? -1 : 1;
      return a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase());
    });
    return list;
  }

  List<Host> searchHosts(String query) {
    final q = query.trim().toLowerCase();
    final list = _data.hosts.where((host) {
      if (q.isEmpty) return true;
      return host.displayName.toLowerCase().contains(q) ||
          host.address.toLowerCase().contains(q) ||
          host.username.toLowerCase().contains(q) ||
          host.tags.any((t) => t.toLowerCase().contains(q)) ||
          (groupById(host.groupId)?.name.toLowerCase().contains(q) ?? false);
    }).toList();
    list.sort((a, b) {
      if (a.favorite != b.favorite) return a.favorite ? -1 : 1;
      return a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase());
    });
    return list;
  }

  List<Host> recentlyUsed({int limit = 4}) {
    final list = _data.hosts.where((h) => h.lastConnectedAt != null).toList()
      ..sort((a, b) => b.lastConnectedAt!.compareTo(a.lastConnectedAt!));
    return list.take(limit).toList();
  }

  String countLabel() {
    final count = _data.hosts.length;
    if (count == 0) return 'No hosts yet';
    if (count == 1) return '1 host';
    return '$count hosts';
  }

  Future<void> load() async {
    _busy = true;
    notifyListeners();
    try {
      _data = await store.load();
      TerminalPalette.customColors = _data.settings.customTerminalColors;
      _lastError = null;
    } catch (error) {
      _lastError = error.toString();
    } finally {
      _busy = false;
      _ready = true;
      notifyListeners();
    }
  }

  Future<void> _persist() async {
    final snapshot = _data;
    _saveQueue = _saveQueue.then((_) => store.save(snapshot)).catchError((Object error) {
      _lastError = error.toString();
      notifyListeners();
    });
    await _saveQueue;
  }

  void _changed({bool persist = true}) {
    notifyListeners();
    if (persist) unawaited(_persist());
  }

  // ---------------------------------------------------------------------------
  // Hosts
  // ---------------------------------------------------------------------------

  Future<Host> addHost(Host host, {String? password}) async {
    final now = DateTime.now();
    final created = host.copyWith(
      id: _uuid.v4(),
      createdAt: host.createdAt ?? now,
      updatedAt: now,
    );
    _data.hosts.add(created);
    if (password != null && password.isNotEmpty) {
      await vault.put(SecretKeys.hostPassword(created.id), password);
    }
    _changed();
    return created;
  }

  Future<void> updateHost(Host host, {String? password, bool updatePassword = false}) async {
    final index = _data.hosts.indexWhere((h) => h.id == host.id);
    if (index == -1) return;
    _data.hosts[index] = host.copyWith(updatedAt: DateTime.now());
    if (updatePassword) {
      if (password == null || password.isEmpty) {
        await vault.remove(SecretKeys.hostPassword(host.id));
      } else {
        await vault.put(SecretKeys.hostPassword(host.id), password);
      }
    }
    _changed();
  }

  Future<void> deleteHost(String id) async {
    _data.hosts.removeWhere((h) => h.id == id);
    _data.openWindows.removeWhere((window) => window.hostId == id);
    if (_data.activeHostId == id) _data.activeHostId = null;
    if (!_data.openWindows.any((window) => window.windowId == _data.activeWindowId)) {
      _data.activeWindowId = null;
    }
    _data.forwards.removeWhere((f) => f.hostId == id);
    await vault.remove(SecretKeys.hostPassword(id));
    _data.history.removeWhere((h) => h.hostId == id);
    _changed();
  }

  Future<void> patchHost(String id, Host Function(Host host) update) async {
    final index = _data.hosts.indexWhere((h) => h.id == id);
    if (index == -1) return;
    _data.hosts[index] = update(_data.hosts[index]).copyWith(updatedAt: DateTime.now());
    _changed();
  }

  Future<void> toggleFavorite(String id) async {
    await patchHost(id, (host) => host.copyWith(favorite: !host.favorite));
  }

  Future<void> markConnected(String id) async {
    await patchHost(id, (host) => host.copyWith(lastConnectedAt: DateTime.now()));
  }

  String? hostPassword(String hostId) => vault.get(SecretKeys.hostPassword(hostId));
  bool hasHostPassword(String hostId) => vault.contains(SecretKeys.hostPassword(hostId));

  Future<void> setHostPassword(String hostId, String? password) async {
    if (password == null || password.isEmpty) {
      await vault.remove(SecretKeys.hostPassword(hostId));
    } else {
      await vault.put(SecretKeys.hostPassword(hostId), password);
    }
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Groups
  // ---------------------------------------------------------------------------

  Future<HostGroup> addGroup(HostGroup group) async {
    final created = group.copyWith(
      id: group.id.isEmpty ? _uuid.v4() : group.id,
      order: group.order == 0 ? _data.groups.length : group.order,
    );
    _data.groups.add(created);
    _changed();
    return created;
  }

  Future<void> updateGroup(HostGroup group) async {
    final index = _data.groups.indexWhere((g) => g.id == group.id);
    if (index == -1) return;
    _data.groups[index] = group;
    _changed();
  }

  Future<void> deleteGroup(String id) async {
    _data.groups.removeWhere((g) => g.id == id);
    for (var i = 0; i < _data.hosts.length; i++) {
      if (_data.hosts[i].groupId == id) {
        _data.hosts[i] = _data.hosts[i].copyWith(clearGroup: true);
      }
    }
    _changed();
  }

  // ---------------------------------------------------------------------------
  // Keys
  // ---------------------------------------------------------------------------

  Future<SshKey> addKey(SshKey key, {required String privateKey, String? passphrase}) async {
    final created = SshKey(
      id: _uuid.v4(),
      name: key.name,
      type: key.type,
      publicKey: key.publicKey,
      fingerprint: key.fingerprint,
      createdAt: DateTime.now(),
      hasPassphrase: (passphrase?.isNotEmpty ?? false) || key.hasPassphrase,
      imported: key.imported,
      comment: key.comment,
    );
    _data.keys.add(created);
    await vault.put(SecretKeys.keyPrivate(created.id), privateKey);
    if (passphrase != null && passphrase.isNotEmpty) {
      await vault.put(SecretKeys.keyPassphrase(created.id), passphrase);
    }
    _changed();
    return created;
  }

  Future<void> updateKey(SshKey key, {String? privateKey, String? passphrase, bool updatePassphrase = false}) async {
    final index = _data.keys.indexWhere((k) => k.id == key.id);
    if (index == -1) return;
    _data.keys[index] = key;
    if (privateKey != null && privateKey.isNotEmpty) {
      await vault.put(SecretKeys.keyPrivate(key.id), privateKey);
    }
    if (updatePassphrase) {
      if (passphrase == null || passphrase.isEmpty) {
        await vault.remove(SecretKeys.keyPassphrase(key.id));
      } else {
        await vault.put(SecretKeys.keyPassphrase(key.id), passphrase);
      }
    }
    _changed();
  }

  Future<void> deleteKey(String id) async {
    _data.keys.removeWhere((k) => k.id == id);
    for (var i = 0; i < _data.hosts.length; i++) {
      if (_data.hosts[i].keyId == id) {
        _data.hosts[i] = _data.hosts[i].copyWith(clearKey: true, authType: HostAuthType.password);
      }
    }
    await vault.remove(SecretKeys.keyPrivate(id));
    await vault.remove(SecretKeys.keyPassphrase(id));
    _changed();
  }

  String? keyPrivate(String keyId) => vault.get(SecretKeys.keyPrivate(keyId));
  String? keyPassphrase(String keyId) => vault.get(SecretKeys.keyPassphrase(keyId));

  // ---------------------------------------------------------------------------
  // Snippets
  // ---------------------------------------------------------------------------

  Future<Snippet> addSnippet(Snippet snippet) async {
    final created = Snippet(
      id: _uuid.v4(),
      name: snippet.name,
      command: snippet.command,
      description: snippet.description,
      tags: snippet.tags,
      favorite: snippet.favorite,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    _data.snippets.add(created);
    _changed();
    return created;
  }

  Future<void> updateSnippet(Snippet snippet) async {
    final index = _data.snippets.indexWhere((s) => s.id == snippet.id);
    if (index == -1) return;
    _data.snippets[index] = snippet.copyWith(updatedAt: DateTime.now());
    _changed();
  }

  Future<void> deleteSnippet(String id) async {
    _data.snippets.removeWhere((s) => s.id == id);
    _changed();
  }

  List<String> get snippetTags {
    final tags = <String>{};
    for (final snippet in _data.snippets) {
      tags.addAll(snippet.tags);
    }
    const platformOrder = {'linux': 0, 'macos': 1, 'windows': 2};
    final list = tags.toList()
      ..sort((a, b) {
        final pa = platformOrder[a] ?? 3;
        final pb = platformOrder[b] ?? 3;
        if (pa != pb) return pa.compareTo(pb);
        return a.compareTo(b);
      });
    return list;
  }

  // ---------------------------------------------------------------------------
  // Forwarding rules
  // ---------------------------------------------------------------------------

  Future<ForwardRule> addForward(ForwardRule rule) async {
    final created = ForwardRule(
      id: _uuid.v4(),
      name: rule.name,
      hostId: rule.hostId,
      type: rule.type,
      bindHost: rule.bindHost,
      bindPort: rule.bindPort,
      targetHost: rule.targetHost,
      targetPort: rule.targetPort,
      autoStart: rule.autoStart,
      createdAt: DateTime.now(),
    );
    _data.forwards.add(created);
    _changed();
    return created;
  }

  Future<void> updateForward(ForwardRule rule) async {
    final index = _data.forwards.indexWhere((f) => f.id == rule.id);
    if (index == -1) return;
    _data.forwards[index] = rule;
    _changed();
  }

  Future<void> deleteForward(String id) async {
    _data.forwards.removeWhere((f) => f.id == id);
    _changed();
  }

  List<ForwardRule> forwardsForHost(String hostId) =>
      _data.forwards.where((f) => f.hostId == hostId).toList();

  // ---------------------------------------------------------------------------
  // Known hosts
  // ---------------------------------------------------------------------------

  KnownHost? knownHostFor(String host, int port) {
    final normalized = host.toLowerCase();
    for (final entry in _data.knownHosts) {
      if (entry.host.toLowerCase() == normalized && entry.port == port) return entry;
    }
    return null;
  }

  Future<void> trustHost({required String host, required int port, required String keyType, required String fingerprint}) async {
    final existing = knownHostFor(host, port);
    _data.knownHosts.removeWhere((k) => k.host.toLowerCase() == host.toLowerCase() && k.port == port);
    _data.knownHosts.add(KnownHost(
      id: existing?.id ?? _uuid.v4(),
      host: host,
      port: port,
      keyType: keyType,
      fingerprint: fingerprint,
      addedAt: DateTime.now(),
    ));
    _changed();
  }

  Future<void> forgetHost(String id) async {
    _data.knownHosts.removeWhere((k) => k.id == id);
    _changed();
  }

  // ---------------------------------------------------------------------------
  // History
  // ---------------------------------------------------------------------------

  /// One-time migration for installs created before session persistence was
  /// enabled by default. Explicit choices made after this version are kept.
  Future<void> ensureSessionDefaults() async {
    var changed = false;
    if (_data.settings.sessionPersistenceVersion < 1) {
      _data.settings = _data.settings.copyWith(
        persistWithTmux: true,
        resumeSessions: true,
        sessionPersistenceVersion: 1,
      );
      changed = true;
    }
    if (proPreview && !_data.settings.proActive) {
      _data.settings = _data.settings.copyWith(proActive: true, proPlan: 'preview');
      changed = true;
    }
    if (_data.settings.notificationsDefaultVersion < 1) {
      _data.settings = _data.settings.copyWith(
        sessionNotifications: true,
        notificationsDefaultVersion: 1,
      );
      changed = true;
    }
    if (changed) _changed();
  }

  Future<void> setOpenSessionState(List<OpenWindow> windows, String? activeWindowId) async {
    final same = _data.openWindows.length == windows.length &&
        List.generate(windows.length, (index) {
          final current = _data.openWindows[index];
          final next = windows[index];
          return current.windowId == next.windowId &&
              current.hostId == next.hostId &&
              current.shell == next.shell &&
              current.isDemo == next.isDemo &&
              current.persistent == next.persistent;
        }).every((same) => same);
    if (same && _data.activeWindowId == activeWindowId) return;
    _data.openWindows
      ..clear()
      ..addAll(windows);
    _data.activeWindowId = activeWindowId;
    _data.activeHostId = null;
    for (final window in windows) {
      if (window.windowId == activeWindowId) {
        _data.activeHostId = window.hostId;
        break;
      }
    }
    _changed();
  }

  Future<void> deleteHistoryEntry(String id) async {
    _data.history.removeWhere((entry) => entry.id == id);
    _changed();
  }

  Future<void> addHistory(String command, {String? hostId, String hostLabel = '', String source = 'terminal'}) async {
    final trimmed = command.trim();
    if (trimmed.isEmpty || !settings.historyEnabled) return;
    _data.history.insert(
      0,
      CommandHistoryEntry(
        id: _uuid.v4(),
        command: trimmed,
        at: DateTime.now(),
        hostId: hostId,
        hostLabel: hostLabel,
        source: source,
      ),
    );
    if (_data.history.length > settings.historyLimit) {
      _data.history.removeRange(settings.historyLimit, _data.history.length);
    }
    _changed();
  }

  Future<void> clearHistory() async {
    _data.history.clear();
    _changed();
  }

  List<CommandHistoryEntry> historyForHost(String hostId, {int limit = 30}) {
    return _data.history.where((h) => h.hostId == hostId).take(limit).toList();
  }

  // ---------------------------------------------------------------------------
  // Settings
  // ---------------------------------------------------------------------------

  String? get aiApiKey => vault.get(SecretKeys.aiApiKey);

  bool get aiConfigured =>
      _data.settings.aiEnabled &&
      _data.settings.aiBaseUrl.trim().isNotEmpty &&
      _data.settings.aiModel.trim().isNotEmpty &&
      (aiApiKey?.isNotEmpty == true || _data.settings.aiBaseUrl.contains('localhost') || _data.settings.aiBaseUrl.contains('127.0.0.1'));

  bool get appLockHasPin => (vault.get(SecretKeys.appLockPin) ?? '').isNotEmpty;

  Future<void> setAppLockPin(String pin) async {
    final salt = base64Encode(List<int>.generate(16, (_) => Random.secure().nextInt(256)));
    final hash = await Sha256().hash(utf8.encode('$salt:$pin'));
    await vault.put(SecretKeys.appLockPin, '$salt:${base64Encode(hash.bytes)}');
    _changed();
  }

  Future<bool> verifyAppLockPin(String pin) async {
    final stored = vault.get(SecretKeys.appLockPin);
    if (stored == null || stored.isEmpty) return false;
    final separator = stored.indexOf(':');
    if (separator <= 0) return false;
    final salt = stored.substring(0, separator);
    final expected = stored.substring(separator + 1);
    final hash = await Sha256().hash(utf8.encode('$salt:$pin'));
    final actual = base64Encode(hash.bytes);
    if (actual.length != expected.length) return false;
    var diff = 0;
    for (var i = 0; i < actual.length; i++) {
      diff |= actual.codeUnitAt(i) ^ expected.codeUnitAt(i);
    }
    return diff == 0;
  }

  Future<void> clearAppLockPin() async {
    await vault.remove(SecretKeys.appLockPin);
    _changed();
  }

  Future<void> setAiApiKey(String? key) async {
    await vault.put(SecretKeys.aiApiKey, key?.trim());
    _changed();
  }

  Future<void> updateSettings(AppSettings next) async {
    _data.settings = next;
    TerminalPalette.customColors = next.customTerminalColors;
    _changed();
  }

  Future<void> completeOnboarding() async {
    _data.settings = _data.settings.copyWith(onboardingComplete: true, hasSeenWelcome: true);
    _changed();
  }

  Future<void> setThemeMode(AppThemeMode mode) async {
    await updateSettings(_data.settings.copyWith(themeMode: mode));
  }

  Future<void> setAccent(String name) async {
    await updateSettings(_data.settings.copyWith(accentName: name));
  }

  Future<void> setTerminalPalette(String id) async {
    await updateSettings(_data.settings.copyWith(terminalPaletteId: id));
  }

  Future<void> applyTerminalTheme(
    String paletteId, {
    bool allHosts = false,
    bool asDefault = false,
    Set<String> hostIds = const {},
  }) async {
    if (allHosts) {
      for (var index = 0; index < _data.hosts.length; index++) {
        _data.hosts[index] = _data.hosts[index].copyWith(clearPalette: true);
      }
      _data.settings = _data.settings.copyWith(terminalPaletteId: paletteId);
    } else if (asDefault) {
      _data.settings = _data.settings.copyWith(terminalPaletteId: paletteId);
    } else {
      for (var index = 0; index < _data.hosts.length; index++) {
        if (hostIds.contains(_data.hosts[index].id)) {
          _data.hosts[index] = _data.hosts[index].copyWith(terminalPaletteId: paletteId);
        }
      }
    }
    _changed();
  }

  Future<void> setProActive(bool active, {String plan = ''}) async {
    await updateSettings(_data.settings.copyWith(proActive: active, proPlan: plan));
  }

  Future<void> setTerminalFontSize(double size) async {
    await updateSettings(_data.settings.copyWith(terminalFontSize: size.clamp(9, 24)));
  }

  // ---------------------------------------------------------------------------
  // Import / export / reset
  // ---------------------------------------------------------------------------

  Future<String> exportJson({bool includeSecrets = false}) async {
    // Make sure the latest in-memory state is on disk before exporting.
    await store.save(_data);
    return store.exportData(includeSecrets: includeSecrets);
  }

  Future<void> importJson(String raw, {bool includeSecrets = false}) async {
    _data = await store.importData(raw, includeSecrets: includeSecrets);
    if (!includeSecrets) {
      // The PIN lives in the secret vault, so a secrets-free restore would
      // otherwise leave app lock enabled without any way to unlock it.
      _data.settings = _data.settings.copyWith(
        appLockEnabled: false,
        appLockTimeoutSeconds: 0,
      );
    }
    TerminalPalette.customColors = _data.settings.customTerminalColors;
    await FontManager.loadAll(_data.settings.importedFonts);
    _changed();
  }

  Future<void> resetEverything() async {
    await store.wipe();
    _data = AppData();
    _changed();
  }

  Future<void> reload() async {
    _data = await store.load();
    TerminalPalette.customColors = _data.settings.customTerminalColors;
    _changed();
  }

  // ---------------------------------------------------------------------------
  // Demo content
  // ---------------------------------------------------------------------------

  /// Adds the bundled command library once per install. Deleting a command
  /// later does not bring it back.
  Future<void> ensureCommandLibrary() async {
    const version = 1;
    if (_data.settings.commandLibraryVersion >= version) return;
    final existing = _data.snippets.map((snippet) => snippet.name.toLowerCase()).toSet();
    final now = DateTime.now();
    for (final command in starterCommands) {
      if (existing.contains(command.name.toLowerCase())) continue;
      _data.snippets.add(Snippet(
        id: _uuid.v4(),
        name: command.name,
        command: command.command,
        description: command.description,
        tags: command.tags,
        favorite: command.favorite,
        createdAt: now,
        updatedAt: now,
      ));
    }
    _data.settings = _data.settings.copyWith(commandLibraryVersion: version);
    _changed();
  }

  Future<void> seedStarterContent() async {
    if (_data.snippets.isEmpty) {
      final now = DateTime.now();
      _data.snippets.addAll([
        Snippet(
          id: _uuid.v4(),
          name: 'System overview',
          command: 'uptime && free -h && df -h',
          description: 'Quick health check for any Linux host.',
          tags: const ['system', 'linux'],
          favorite: true,
          createdAt: now,
        ),
        Snippet(
          id: _uuid.v4(),
          name: 'Docker status',
          command: 'docker ps --format "table {{.Names}}\\t{{.Status}}\\t{{.Ports}}"',
          description: 'Running containers with ports.',
          tags: const ['docker'],
          favorite: true,
          createdAt: now,
        ),
        Snippet(
          id: _uuid.v4(),
          name: 'Follow application log',
          command: 'journalctl -u {{env:SERVICE}} -f -n 200',
          description: 'Tail a systemd service defined in host environment variables.',
          tags: const ['logs'],
          createdAt: now,
        ),
        Snippet(
          id: _uuid.v4(),
          name: 'Git pull and restart',
          command: 'cd {{env:APP_DIR}} && git pull --ff-only && echo "Restart {{env:SERVICE}} when ready"',
          description: 'Safe fast-forward pull for deploy directories.',
          tags: const ['deploy', 'git'],
          createdAt: now,
        ),
      ]);
    }
    if (_data.groups.isEmpty) {
      _data.groups.addAll([
        HostGroup(id: _uuid.v4(), name: 'Production', colorIndex: 1, order: 0),
        HostGroup(id: _uuid.v4(), name: 'Homelab', colorIndex: 2, order: 1),
      ]);
    }
    _data.settings = _data.settings.copyWith(onboardingComplete: true, hasSeenWelcome: true);
    await ensureCommandLibrary();
    _changed();
  }
}
