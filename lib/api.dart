import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

/// Kesalahan dari server atau jaringan, dengan jenis yang bisa ditampilkan berbeda di layar.
class ApiError implements Exception {
  final int code; // 0 = jaringan/offline
  final String message;
  ApiError(this.code, this.message);
  bool get offline => code == 0;
  bool get unauthorized => code == 401;
  bool get forbidden => code == 403;
  @override
  String toString() => message;
}

/// Satu event dari GET /api/v1/chat/stream/{task_id}.
class StreamEvent {
  final int seq;
  final String event;
  final Map<String, dynamic> data;
  StreamEvent(this.seq, this.event, this.data);
}

/// Klien /api/v1. Alamat server dan token disimpan di penyimpanan aman perangkat.
class Api {
  static const _store = FlutterSecureStorage();
  static final Api instance = Api._();
  Api._();

  String base = '';
  String? token;
  final http.Client _client = http.Client();

  bool get loggedIn => base.isNotEmpty && token != null;

  /// Setelan kecil di perangkat (mis. percakapan terakhir yang dibuka).
  Future<String?> pref(String key) => _store.read(key: 'pref_$key');
  Future<void> setPref(String key, String? value) =>
      value == null ? _store.delete(key: 'pref_$key') : _store.write(key: 'pref_$key', value: value);

  Future<void> load() async {
    base = await _store.read(key: 'base') ?? '';
    token = await _store.read(key: 'token');
  }

  static String normalize(String url) {
    var u = url.trim();
    if (u.isEmpty) return u;
    if (!u.startsWith('http://') && !u.startsWith('https://')) u = 'https://$u';
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    if (u.endsWith('/api/v1')) u = u.substring(0, u.length - 7);
    return u;
  }

  static bool insecure(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme == 'https') return false;
    final h = uri.host;
    return !(h == 'localhost' || h == '127.0.0.1' || h.startsWith('10.') || h.startsWith('192.168.') || h.startsWith('100.'));
  }

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  Uri _u(String path, [Map<String, String>? q]) => Uri.parse('$base/api/v1$path').replace(queryParameters: q);

  Future<dynamic> _do(Future<http.Response> Function() call, {Duration timeout = const Duration(seconds: 25)}) async {
    http.Response r;
    try {
      r = await call().timeout(timeout);
    } on TimeoutException {
      throw ApiError(0, 'Server tidak menjawab. Periksa koneksi atau alamat server.');
    } catch (_) {
      throw ApiError(0, 'Tidak bisa terhubung ke server. Periksa internet dan alamat server.');
    }
    dynamic body;
    try {
      body = r.body.isEmpty ? {} : jsonDecode(utf8.decode(r.bodyBytes));
    } catch (_) {
      body = {};
    }
    if (r.statusCode >= 400) {
      final msg = body is Map && body['error'] != null ? body['error'].toString() : 'Kesalahan server (${r.statusCode})';
      if (r.statusCode == 401 && token != null) await logout(local: true);
      throw ApiError(r.statusCode, msg);
    }
    return body;
  }

  Future<dynamic> get(String path, [Map<String, String>? q]) => _do(() => _client.get(_u(path, q), headers: _headers));
  Future<dynamic> post(String path, [Map<String, dynamic>? b, Duration timeout = const Duration(seconds: 25)]) =>
      _do(() => _client.post(_u(path), headers: _headers, body: jsonEncode(b ?? {})), timeout: timeout);
  Future<dynamic> patch(String path, Map<String, dynamic> b) =>
      _do(() => _client.patch(_u(path), headers: _headers, body: jsonEncode(b)));
  Future<dynamic> delete(String path, [Map<String, dynamic>? b]) =>
      _do(() => _client.delete(_u(path), headers: _headers, body: b == null ? null : jsonEncode(b)));

  /// Unggah lampiran chat (base64 di JSON). Waktu tunggu lebih panjang karena file bisa besar.
  Future<Map> upload(String name, Uint8List bytes, {int? conversationId}) async => await _do(
      () => _client.post(_u('/files'),
          headers: _headers,
          body: jsonEncode({'name': name, 'data': base64Encode(bytes), 'conversation_id': ?conversationId})),
      timeout: const Duration(minutes: 3)) as Map;

  /// Isi file apa adanya (gambar, dokumen, APK) dari /files/{id}/content.
  Future<Uint8List> bytes(String path) async {
    http.Response r;
    try {
      r = await _client.get(_u(path), headers: {if (token != null) 'Authorization': 'Bearer $token'}).timeout(const Duration(minutes: 3));
    } catch (_) {
      throw ApiError(0, 'Tidak bisa mengunduh file. Periksa internet.');
    }
    if (r.statusCode >= 400) {
      String msg = 'Gagal mengunduh (${r.statusCode})';
      try {
        msg = (jsonDecode(utf8.decode(r.bodyBytes)) as Map)['error']?.toString() ?? msg;
      } catch (_) {}
      throw ApiError(r.statusCode, msg);
    }
    return r.bodyBytes;
  }

  Future<void> login(String server, String password, String device) async {
    base = normalize(server);
    token = null;
    final r = await post('/auth/login', {'password': password, 'device': device});
    token = r['token'] as String;
    await _store.write(key: 'base', value: base);
    await _store.write(key: 'token', value: token);
  }

  Future<void> logout({bool local = false}) async {
    if (!local && token != null) {
      try {
        await post('/auth/logout');
      } catch (_) {}
    }
    token = null;
    await _store.delete(key: 'token');
  }

  /// SSE: menyambung lagi otomatis (Last-Event-ID) bila koneksi putus, sampai tugas selesai.
  Stream<StreamEvent> stream(int taskId) async* {
    var after = 0;
    var tries = 0;
    while (true) {
      var done = false;
      try {
        final req = http.Request('GET', _u('/chat/stream/$taskId'))
          ..headers.addAll({..._headers, 'Accept': 'text/event-stream', 'Last-Event-ID': '$after'});
        final res = await _client.send(req);
        if (res.statusCode != 200) throw ApiError(res.statusCode, 'Stream ditolak (${res.statusCode})');
        tries = 0;
        String? ev;
        int? id;
        final data = StringBuffer();
        await for (final line in res.stream.transform(utf8.decoder).transform(const LineSplitter())) {
          if (line.startsWith('event: ')) {
            ev = line.substring(7);
          } else if (line.startsWith('id: ')) {
            id = int.tryParse(line.substring(4));
          } else if (line.startsWith('data: ')) {
            data.write(line.substring(6));
          } else if (line.isEmpty && ev != null) {
            final d = jsonDecode(data.toString()) as Map<String, dynamic>;
            after = id ?? after;
            yield StreamEvent(after, ev, d);
            if (ev == 'task.completed' || ev == 'task.failed') done = true;
            ev = null;
            id = null;
            data.clear();
          }
        }
      } on ApiError {
        rethrow;
      } catch (_) {
        if (++tries > 5) throw ApiError(0, 'Koneksi stream terputus.');
        await Future.delayed(Duration(seconds: 2 * tries));
        continue;
      }
      if (done) return;
      // stream berakhir tanpa event akhir (mis. batas 30 menit): cek status tugas
      final t = await get('/tasks/$taskId');
      if (['completed', 'failed', 'cancelled'].contains(t['status'])) {
        yield StreamEvent(after + 1, t['status'] == 'completed' ? 'task.completed' : 'task.failed',
            t['status'] == 'completed' ? {'text': t['result']} : {'error': t['result'], 'cancelled': t['status'] == 'cancelled'});
        return;
      }
    }
  }
}
