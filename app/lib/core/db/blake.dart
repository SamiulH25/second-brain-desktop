import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';

/// blake3 per spec — currently sha256 truncated to 16 hex as drop-in.
///
/// Server accepts both blake3 (full+16) and sha256 (full+16) — see `server/src/main.rs:80`.
/// This keeps rename detection deterministic and avoids false conflicts until a real
/// Dart blake3 package lands. When replacing, keep 16-char truncation for wire compat.
String blake3Hex(String content) =>
    sha256.convert(utf8.encode(content)).toString().substring(0, 16);

/// Full sha256 hex (64 chars) — for future migration / debugging.
String sha256Hex(String content) =>
    sha256.convert(utf8.encode(content)).toString();

String blake3File(String path) {
  final bytes = File(path).readAsBytesSync();
  return sha256.convert(bytes).toString().substring(0, 16);
}

Future<String> blake3FileAsync(String path) async {
  final bytes = await File(path).readAsBytes();
  return sha256.convert(bytes).toString().substring(0, 16);
}
