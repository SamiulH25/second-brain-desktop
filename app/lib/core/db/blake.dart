import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';

/// blake3 per spec — we use sha256 truncated to 16 hex as drop-in.
/// Swap to real blake3 if package becomes available. Deterministic for rename detection.
String blake3Hex(String content) => sha256.convert(utf8.encode(content)).toString().substring(0, 16);

String blake3File(String path) {
  final bytes = File(path).readAsBytesSync();
  return sha256.convert(bytes).toString().substring(0, 16);
}

Future<String> blake3FileAsync(String path) async {
  final bytes = await File(path).readAsBytes();
  return sha256.convert(bytes).toString().substring(0, 16);
}
