import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ulid/ulid.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../vault/vault.dart';
import '../db/app_db.dart';
import '../db/blake.dart';

class SyncService {
  final Vault vault;
  final AppDb db;
  final Dio dio;
  final FlutterSecureStorage secure = const FlutterSecureStorage();
  static const _kUrl = 'sync_url';
  static const _kToken = 'sync_token';
  static const _kSeq = 'sync_last_seq';
  static const _kDeviceId = 'sync_device_id';

  StreamSubscription? _wsSub;
  Timer? _pollTimer;

  SyncService({required this.vault, required this.db}) : dio = Dio(BaseOptions(connectTimeout: const Duration(seconds: 8), receiveTimeout: const Duration(seconds: 20)));

  Future<String> get deviceId async {
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString(_kDeviceId);
    if (id == null) {
      id = Ulid().toString();
      await prefs.setString(_kDeviceId, id);
    }
    return id;
  }

  Future<String?> get serverUrl async => await secure.read(key: _kUrl);
  Future<String?> get token async => await secure.read(key: _kToken);

  Future<void> pair(String url, String tok) async {
    await secure.write(key: _kUrl, value: url.replaceAll(RegExp(r'/+$'), ''));
    await secure.write(key: _kToken, value: tok);
    await testConnection();
  }

  Future<void> unpair() async {
    await secure.delete(key: _kUrl);
    await secure.delete(key: _kToken);
    await disconnect();
  }

  Future<bool> isPaired() async => (await serverUrl) != null && (await token) != null;

  Map<String, String> _headers(String tok) => {'Authorization': 'Bearer $tok'};

  Future<bool> testConnection() async {
    final url = await serverUrl;
    final tok = await token;
    if (url == null || tok == null) return false;
    try {
      final r = await dio.get('$url/health', options: Options(headers: _headers(tok)));
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<int> _lastSeq() async {
    final p = await SharedPreferences.getInstance();
    return p.getInt(_kSeq) ?? 0;
  }

  Future<void> _setLastSeq(int s) async {
    final p = await SharedPreferences.getInstance();
    await p.setInt(_kSeq, s);
  }

  Future<void> pull() async {
    final url = await serverUrl;
    final tok = await token;
    if (url == null || tok == null) return;
    final since = await _lastSeq();
    try {
      final r = await dio.get('$url/sync/pull', queryParameters: {'since': since}, options: Options(headers: _headers(tok)));
      final data = r.data as Map<String, dynamic>;
      final seq = (data['seq'] as num?)?.toInt() ?? since;
      final changes = (data['changes'] as List?) ?? [];
      for (final c in changes) {
        final m = c as Map<String, dynamic>;
        final op = m['op']?.toString() ?? 'upsert';
        final path = m['path']?.toString() ?? '';
        final content = m['content']?.toString();
        final cseq = (m['seq'] as num?)?.toInt();
        if (path.isEmpty) continue;
        final full = File('${vault.path}/$path');
        if (op == 'delete') {
          if (await full.exists()) await full.delete();
        } else if (content != null) {
          await full.parent.create(recursive: true);
          await full.writeAsString(content);
        }
        if (cseq != null && cseq > since) {
          await _setLastSeq(cseq);
        }
      }
      if (seq > since) await _setLastSeq(seq);
    } catch (_) {}
  }

  Future<void> push() async {
    final url = await serverUrl;
    final tok = await token;
    if (url == null || tok == null) return;
    final dev = await deviceId;
    final notes = await vault.scan();
    final changes = <Map<String, dynamic>>[];
    for (final n in notes) {
      final hash = blake3Hex(n.raw);
      changes.add({'op': 'upsert', 'entity': 'note', 'path': n.path, 'hash': hash, 'content': n.raw, 'deviceId': dev, 'timestamp': DateTime.now().toUtc().toIso8601String()});
      if (changes.length >= 50) break; // batch
    }
    if (changes.isEmpty) return;
    try {
      final r = await dio.post('$url/sync/push', data: {'changes': changes, 'device_id': dev}, options: Options(headers: _headers(tok)));
      final seq = (r.data['seq'] as num?)?.toInt();
      if (seq != null) await _setLastSeq(seq);
      // If conflict returned, server would include conflict flag — handle by writing conflict file
      // For now, ignore
    } catch (e) {
      if (e is DioException && e.response?.statusCode == 409) {
        // conflict: write conflict file
        try {
          final data = e.response?.data as Map<String, dynamic>?;
          final serverBody = data?['serverBody']?.toString() ?? '';
          if (serverBody.isNotEmpty) {
            final conflictPath = 'notes/_conflicts/conflict-${DateTime.now().toIso8601String().replaceAll(':', '-')}.md';
            final f = File('${vault.path}/$conflictPath');
            await f.parent.create(recursive: true);
            await f.writeAsString(serverBody);
          }
        } catch (_) {}
      }
      // queue to outbox via sync_logs
      final ts = DateTime.now().toUtc().toIso8601String();
      for (final c in changes) {
        await db.into(db.syncLogs).insert(SyncLogsCompanion(entity: Value(c['entity'].toString()), entityId: Value(c['path'].toString()), op: Value(c['op'].toString()), hash: Value(c['hash']?.toString()), ts: Value(ts), body: Value(jsonEncode(c)), deviceId: Value(dev)));
      }
    }
  }

  /// Drain outbox on reconnect — retry up to 50 pending
  Future<void> retryOutbox() async {
    final url = await serverUrl;
    final tok = await token;
    if (url == null || tok == null) return;
    final pending = await (db.select(db.syncLogs)..limit(50)).get();
    if (pending.isEmpty) return;
    final changes = pending.map((r) => r.body != null ? jsonDecode(r.body!) : {}).whereType<Map<String, dynamic>>().toList();
    if (changes.isEmpty) return;
    try {
      final dev = await deviceId;
      final r = await dio.post('$url/sync/push', data: {'changes': changes, 'device_id': dev}, options: Options(headers: _headers(tok)));
      final seq = (r.data['seq'] as num?)?.toInt();
      if (seq != null) await _setLastSeq(seq);
      // clear drained
      for (final p in pending) {
        await (db.delete(db.syncLogs)..where((t) => t.seq.equals(p.seq))).go();
      }
    } catch (_) {}
  }

  Future<void> connectWs(void Function(Map<String, dynamic> msg) onMsg) async {
    final url = await serverUrl;
    final tok = await token;
    if (url == null || tok == null) return;
    try {
      final wsUrl = url.replaceFirst(RegExp(r'^http'), 'ws') + '/sync/stream';
      final ch = WebSocketChannel.connect(Uri.parse(wsUrl), protocols: ['Bearer $tok']);
      _wsSub = ch.stream.listen((data) {
        try {
          final m = jsonDecode(data.toString()) as Map<String, dynamic>;
          onMsg(m);
        } catch (_) {}
      }, onError: (_) {}, onDone: () => _reconnectWs(onMsg));
    } catch (_) {
      _reconnectWs(onMsg);
    }
  }

  void _reconnectWs(void Function(Map<String, dynamic>) onMsg) {
    Future.delayed(const Duration(seconds: 7), () => connectWs(onMsg));
  }

  Future<void> startPolling() async {
    _pollTimer?.cancel();
    await pull();
    await retryOutbox();
    _pollTimer = Timer.periodic(const Duration(seconds: 30), (_) async {
      await pull();
      await retryOutbox();
    });
    await connectWs((_) async {
      await pull();
      await retryOutbox();
    });
  }

  Future<void> disconnect() async {
    await _wsSub?.cancel();
    _pollTimer?.cancel();
    _wsSub = null;
    _pollTimer = null;
  }

  Future<int> outboxCount() async {
    final rows = await db.select(db.syncLogs).get();
    return rows.length;
  }
}
