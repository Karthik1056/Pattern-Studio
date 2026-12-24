import 'dart:convert';
import 'dart:typed_data';

import 'paste.dart';
import 'store.dart';

const _format = 'pattern-studio-protected-backup';

Record? protectedBackup(String text) {
  final data = jsonDecode(text);
  if (data is! Record) throw const FormatException('Invalid backup file.');
  return data['format'] == _format ? data : null;
}

Future<String> protectBackup(String text, String passphrase) async {
  final parts = await platform.invokeMapMethod<String, Uint8List>(
    'protectBackup',
    {
      'passphrase': passphrase,
      'plaintext': Uint8List.fromList(utf8.encode(text)),
    },
  );
  if (parts == null)
    throw const FormatException('Could not protect the backup.');
  return jsonEncode({
    'format': _format,
    'version': 1,
    for (final key in ['salt', 'nonce', 'ciphertext'])
      key: base64Encode(parts[key]!),
  });
}

Future<String> openProtectedBackup(Record data, String passphrase) async {
  Uint8List part(String key) {
    final value = data[key];
    if (value is! String)
      throw const FormatException('Invalid protected backup.');
    return base64Decode(value);
  }

  if (data['version'] != 1) {
    throw const FormatException(
      'This protected backup version is unsupported.',
    );
  }
  final plaintext = await platform
      .invokeMethod<Uint8List>('openProtectedBackup', {
        'passphrase': passphrase,
        'salt': part('salt'),
        'nonce': part('nonce'),
        'ciphertext': part('ciphertext'),
      });
  if (plaintext == null)
    throw const FormatException('Could not open the backup.');
  return utf8.decode(plaintext);
}
