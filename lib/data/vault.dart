import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Encrypted secret storage.
///
/// Secrets (passwords, private keys, passphrases) never touch the plain JSON
/// store. They live in memory after unlock and are persisted as one AES-GCM
/// blob. The 256-bit vault key is kept in the platform keychain when possible
/// and otherwise in a `0600` key file next to the app data.
class SecretVault {
  SecretVault({required this.supportDirectory});

  final Directory supportDirectory;
  static const _secureKeyName = 'sshlink.vault.master-key.v1';
  static const _securityFileName = 'security.json';
  static const _vaultFileName = 'vault.bin';

  final _secureStorage = const FlutterSecureStorage(
    aOptions: AndroidOptions(),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
    mOptions: MacOsOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
  );

  final _algorithm = AesGcm.with256bits();
  final Map<String, String> _secrets = <String, String>{};
  Uint8List? _masterKey;
  String _keySource = 'file';
  bool _initialized = false;
  bool _loadFailed = false;
  String? _loadError;

  bool get isInitialized => _initialized;
  bool get loadFailed => _loadFailed;
  String? get loadError => _loadError;
  String get keySource => _keySource;
  int get secretCount => _secrets.length;

  File get _securityFile => File('${supportDirectory.path}/$_securityFileName');
  File get _vaultFile => File('${supportDirectory.path}/$_vaultFileName');
  File get _keyFile => File('${supportDirectory.path}/.vault_key');

  Future<void> init() async {
    if (_initialized) return;
    await supportDirectory.create(recursive: true);

    final meta = await _readSecurityMeta();
    _keySource = meta['keySource'] as String? ?? '';
    final hasVault = await _vaultFile.exists() && await _vaultFile.length() > 0;

    if (_keySource.isEmpty) {
      // A vault without a recorded key source means the key was lost (device
      // restore, keychain reset). Never replace it with a fresh key: that
      // would silently destroy every saved password and private key.
      if (hasVault) {
        final recovered = await _readKey('secure') ?? await _readKey('file');
        if (recovered == null) {
          _loadFailed = true;
          _loadError = 'The vault key is missing. The encrypted vault was kept intact.';
          _initialized = true;
          return;
        }
        _masterKey = recovered;
        _keySource = await _readKey('secure') != null ? 'secure' : 'file';
        await _writeSecurityMeta();
      } else {
        _keySource = await _provisionKey();
        await _writeSecurityMeta();
      }
    } else {
      _masterKey = await _readKey(_keySource);
      if (_masterKey == null) {
        // The preferred source is unavailable (for example a locked keychain
        // after a restore). Fall back to the other source when it has a key.
        final alternate = _keySource == 'secure' ? 'file' : 'secure';
        final key = await _readKey(alternate);
        if (key != null) {
          _masterKey = key;
          _keySource = alternate;
          await _writeSecurityMeta();
        } else if (hasVault) {
          _loadFailed = true;
          _loadError = 'The vault key is missing. The encrypted vault was kept intact.';
          _initialized = true;
          return;
        } else {
          _masterKey = _randomKey();
          await _storeKey(_keySource, _masterKey!);
          await _writeSecurityMeta();
        }
      }
    }

    await _loadVault();
    _initialized = true;
  }

  Future<String> _provisionKey() async {
    try {
      final existing = await _secureStorage.read(key: _secureKeyName);
      if (existing != null && existing.isNotEmpty) {
        _masterKey = base64Decode(existing);
        return 'secure';
      }
      final key = _randomKey();
      await _secureStorage.write(key: _secureKeyName, value: base64Encode(key));
      _masterKey = key;
      return 'secure';
    } catch (_) {
      // Keychain/libsecret is not available. Use a local key file.
      final key = await _readFileKey() ?? _randomKey();
      await _writeFileKey(key);
      _masterKey = key;
      return 'file';
    }
  }

  Future<Uint8List?> _readKey(String source) async {
    try {
      if (source == 'secure') {
        final value = await _secureStorage.read(key: _secureKeyName);
        if (value == null || value.isEmpty) return null;
        return base64Decode(value);
      }
      return await _readFileKey();
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List?> _readFileKey() async {
    try {
      if (!await _keyFile.exists()) return null;
      final value = (await _keyFile.readAsString()).trim();
      if (value.isEmpty) return null;
      return base64Decode(value);
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeFileKey(Uint8List key) async {
    await _keyFile.writeAsString(base64Encode(key), flush: true);
    try {
      await Process.run('chmod', ['600', _keyFile.path]);
    } catch (_) {
      // chmod is unavailable on Windows; the file still lives inside the
      // per-user application support directory.
    }
  }

  Future<void> _storeKey(String source, Uint8List key) async {
    if (source == 'secure') {
      try {
        await _secureStorage.write(key: _secureKeyName, value: base64Encode(key));
        return;
      } catch (_) {
        _keySource = 'file';
      }
    }
    await _writeFileKey(key);
  }

  Uint8List _randomKey() {
    final random = Random.secure();
    return Uint8List.fromList(List<int>.generate(32, (_) => random.nextInt(256)));
  }

  Future<Map<String, dynamic>> _readSecurityMeta() async {
    try {
      if (!await _securityFile.exists()) return <String, dynamic>{};
      final decoded = jsonDecode(await _securityFile.readAsString());
      return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  Future<void> _writeSecurityMeta() async {
    await _securityFile.writeAsString(jsonEncode({'keySource': _keySource, 'version': 1}));
  }

  Future<void> _loadVault() async {
    if (!await _vaultFile.exists()) return;
    try {
      final bytes = await _vaultFile.readAsBytes();
      if (bytes.isEmpty) return;
      final box = SecretBox.fromConcatenation(bytes, nonceLength: 12, macLength: 16);
      final clear = await _algorithm.decrypt(box, secretKey: SecretKey(_masterKey!));
      final decoded = jsonDecode(utf8.decode(clear));
      if (decoded is Map) {
        for (final entry in decoded.entries) {
          _secrets[entry.key.toString()] = entry.value.toString();
        }
      }
    } catch (_) {
      // Keep the encrypted blob intact and refuse to overwrite it. Silently
      // starting with an empty vault would destroy every stored secret on the
      // next save.
      _loadFailed = true;
      _loadError = 'The encrypted vault could not be unlocked.';
      _secrets.clear();
      try {
        final backup = File('${_vaultFile.path}.corrupt.${DateTime.now().millisecondsSinceEpoch}');
        await _vaultFile.copy(backup.path);
      } catch (_) {
        // A backup copy is best effort.
      }
    }
  }

  Future<void> save() async {
    if (!_initialized || _loadFailed || _masterKey == null) return;
    final plain = utf8.encode(jsonEncode(_secrets));
    final box = await _algorithm.encrypt(plain, secretKey: SecretKey(_masterKey!));
    final bytes = box.concatenation();
    final tmp = File('${_vaultFile.path}.tmp');
    await tmp.writeAsBytes(bytes, flush: true);
    try {
      await tmp.rename(_vaultFile.path);
    } on FileSystemException {
      // Windows does not replace an existing target on rename.
      if (await _vaultFile.exists()) await _vaultFile.delete();
      await tmp.rename(_vaultFile.path);
    }
  }

  String? get(String key) => _secrets[key];

  bool contains(String key) => _secrets.containsKey(key) && _secrets[key]!.isNotEmpty;

  Future<void> put(String key, String? value) async {
    if (value == null || value.isEmpty) {
      _secrets.remove(key);
    } else {
      _secrets[key] = value;
    }
    await save();
  }

  Future<void> remove(String key) async {
    if (_secrets.remove(key) != null) await save();
  }

  Future<void> removeWhere(bool Function(String key) test) async {
    final before = _secrets.length;
    _secrets.removeWhere((key, _) => test(key));
    if (_secrets.length != before) await save();
  }

  Future<void> clear() async {
    _secrets.clear();
    await save();
  }

  /// Enables a future export to include secrets only when explicitly requested.
  Map<String, String> snapshot() => Map<String, String>.unmodifiable(_secrets);
}
