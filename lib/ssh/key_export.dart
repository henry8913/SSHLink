import 'dart:convert';

import 'package:file_picker/file_picker.dart';

import '../data/models/ssh_key.dart';

/// Default file name used when exporting a private key.
String privateKeyFileName(SshKey key) {
  final suffix = switch (key.type) {
    SshKeyType.ed25519 => 'ed25519',
    SshKeyType.rsa => 'rsa',
    SshKeyType.ecdsa => 'ecdsa',
    SshKeyType.imported => 'key',
  };
  final base = key.name
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9._-]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  return '${base.isEmpty ? 'sshlink' : base}_$suffix';
}

/// Opens the native save dialog and writes the PEM private key to the location
/// the user picks. Returns the saved file URI, or null when the user cancels.
Future<Uri?> savePrivateKeyToFile(SshKey key, String pem) {
  return FilePicker.saveFile(
    dialogTitle: 'Save private key',
    fileName: privateKeyFileName(key),
    bytes: utf8.encode(pem),
    mimeType: 'application/octet-stream',
  );
}
