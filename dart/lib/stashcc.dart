/// stashcc — Dart client for stash.cc.cd / client Dart untuk stash.cc.cd.
///
/// Zero dependencies (`dart:io` + `dart:convert` only; SHA-256 is the
/// bundled pure-Dart implementation in `src/sha256.dart`).
/// Tanpa dependency (hanya `dart:io` + `dart:convert`; SHA-256 memakai
/// implementasi Dart murni bawaan di `src/sha256.dart`).
///
/// Plain uploads only: client-side password encryption is available in
/// the JavaScript SDK only, not here.
/// Upload biasa saja: enkripsi password client-side hanya tersedia di
/// SDK JavaScript, bukan di sini.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'src/sha256.dart';

/// Base URL of the service / URL dasar layanan.
const String baseUrl = 'https://stash.cc.cd';

const String _userAgent = 'stashcc-dart/1.0';
const int _chunkSize = 2 * 1024 * 1024; // 2 MB per chunk / per potongan
const int _threshold = 4 * 1024 * 1024; // chunked at >= 4 MB / >= 4 MB dipotong
const int _maxSize = 50 * 1024 * 1024; // 50 MB hard limit / batas keras 50 MB
const Set<String> _expiries = {'5m', '1h', '1d', '1mo', 'forever'};
const Set<int> _maxDownloadsValues = {1, 3, 10};
const Set<String> _reportReasons = {
  'spam',
  'malware',
  'illegal',
  'privacy',
  'other',
};

/// Error returned by the stash server / Error dari server stash.
class StashError implements Exception {
  StashError(this.message, [this.statusCode]);

  final String message;

  /// HTTP status code, when the error came from a response /
  /// Kode status HTTP, bila error berasal dari respons.
  final int? statusCode;

  @override
  String toString() =>
      'StashError${statusCode == null ? '' : ' ($statusCode)'}: $message';
}

void _validateExpiry(String expiry) {
  if (!_expiries.contains(expiry)) {
    throw ArgumentError.value(
        expiry, 'expiry', 'must be one of 5m, 1h, 1d, 1mo, forever');
  }
}

void _validateMaxDownloads(int? maxDownloads) {
  if (maxDownloads != null && !_maxDownloadsValues.contains(maxDownloads)) {
    throw ArgumentError.value(maxDownloads, 'maxDownloads', 'must be 1, 3 or 10');
  }
}

String _randomHex(int bytes) {
  final random = Random.secure();
  return List<int>.generate(bytes, (_) => random.nextInt(256))
      .map((b) => b.toRadixString(16).padLeft(2, '0'))
      .join();
}

/// Minimal MIME guess by extension / Tebakan MIME sederhana dari ekstensi.
String _guessMime(String name) {
  final dot = name.lastIndexOf('.');
  final ext = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  const types = <String, String>{
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'gif': 'image/gif',
    'webp': 'image/webp',
    'svg': 'image/svg+xml',
    'mp4': 'video/mp4',
    'webm': 'video/webm',
    'mov': 'video/quicktime',
    'mp3': 'audio/mpeg',
    'wav': 'audio/wav',
    'ogg': 'audio/ogg',
    'pdf': 'application/pdf',
    'txt': 'text/plain',
    'md': 'text/markdown',
    'json': 'application/json',
    'zip': 'application/zip',
  };
  return types[ext] ?? 'application/octet-stream';
}

String _safeFilename(String name) =>
    name.replaceAll(RegExp(r'["\r\n]'), '_');

/// Sends one request and returns the raw body bytes, throwing
/// [StashError] on HTTP >= 400 / Mengirim satu request dan mengembalikan
/// bytes body mentah, melempar [StashError] pada HTTP >= 400.
Future<List<int>> _requestBytes(
  String method,
  String path, {
  List<int>? body,
  String? contentType,
}) async {
  final client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 30);
  try {
    final request = await client.openUrl(method, Uri.parse('$baseUrl$path'));
    // A custom User-Agent is required by the API /
    // User-Agent sendiri wajib menurut API.
    request.headers.set(HttpHeaders.userAgentHeader, _userAgent);
    if (contentType != null) {
      request.headers.set(HttpHeaders.contentTypeHeader, contentType);
    }
    if (body != null) {
      request.headers.contentLength = body.length;
      request.add(body);
    }
    final response = await request.close();
    final builder = BytesBuilder(copy: false);
    await for (final chunk in response) {
      builder.add(chunk);
    }
    final bytes = builder.takeBytes();
    if (response.statusCode >= 400) {
      var message = 'stash request failed: ${response.statusCode}';
      try {
        final decoded = jsonDecode(utf8.decode(bytes, allowMalformed: true));
        if (decoded is Map && decoded['message'] is String) {
          message = decoded['message'] as String;
        } else if (decoded is Map && decoded['error'] is String) {
          message = decoded['error'] as String;
        }
      } catch (_) {
        // Keep the generic message / Pakai pesan umum saja.
      }
      throw StashError(message, response.statusCode);
    }
    return bytes;
  } finally {
    client.close(force: true);
  }
}

/// Sends a request and decodes the JSON object response / Mengirim
/// request dan men-decode respons objek JSON.
Future<Map<String, dynamic>> _requestJson(
  String method,
  String path, {
  List<int>? body,
  String? contentType,
}) async {
  final bytes = await _requestBytes(method, path,
      body: body, contentType: contentType);
  if (bytes.isEmpty) return <String, dynamic>{};
  final decoded = jsonDecode(utf8.decode(bytes));
  if (decoded is Map<String, dynamic>) return decoded;
  throw StashError('unexpected response from stash server');
}

Future<Map<String, dynamic>> _postJson(
    String path, Map<String, dynamic> payload) {
  return _requestJson('POST', path,
      body: utf8.encode(jsonEncode(payload)),
      contentType: 'application/json');
}

/// Builds a multipart/form-data body / Membangun body multipart/form-data.
({List<int> body, String contentType}) _multipart(
  Map<String, String> fields,
  String fileField,
  String filename,
  List<int> content,
  String mime,
) {
  final boundary = '----stashcc${_randomHex(16)}';
  final builder = BytesBuilder(copy: false);
  fields.forEach((key, value) {
    builder.add(utf8.encode(
        '--$boundary\r\nContent-Disposition: form-data; name="$key"\r\n\r\n$value\r\n'));
  });
  builder.add(utf8.encode(
      '--$boundary\r\nContent-Disposition: form-data; name="$fileField"; '
      'filename="${_safeFilename(filename)}"\r\nContent-Type: $mime\r\n\r\n'));
  builder.add(content);
  builder.add(utf8.encode('\r\n--$boundary--\r\n'));
  return (
    body: builder.takeBytes(),
    contentType: 'multipart/form-data; boundary=$boundary',
  );
}

/// Uploads the file at [path] / Upload file di [path].
///
/// [expiry]: `5m`, `1h`, `1d`, `1mo` or `forever`.
/// [maxDownloads]: `1`, `3` or `10` (null = unlimited / tanpa batas).
/// Max file size 50 MB; files >= 4 MB are uploaded in 2 MB chunks.
/// Ukuran file maks 50 MB; file >= 4 MB diupload per potongan 2 MB.
///
/// Returns a map with `id`, `url`, `dl` and `delete_token` — keep the
/// token, it is shown only once / Mengembalikan map berisi `id`, `url`,
/// `dl` dan `delete_token` — simpan tokennya, cuma muncul sekali.
Future<Map<String, dynamic>> upload(
  String path, {
  String expiry = '1d',
  int? maxDownloads,
}) async {
  final file = File(path);
  final bytes = await file.readAsBytes();
  final name = path.split(Platform.pathSeparator).last;
  return uploadBytes(bytes, name, expiry: expiry, maxDownloads: maxDownloads);
}

/// Uploads raw [bytes] under [name] / Upload [bytes] mentah dengan
/// nama [name]. Same options and result as [upload] / Opsi dan hasil
/// sama seperti [upload].
Future<Map<String, dynamic>> uploadBytes(
  List<int> bytes,
  String name, {
  String expiry = '1d',
  int? maxDownloads,
  String? mime,
}) async {
  _validateExpiry(expiry);
  _validateMaxDownloads(maxDownloads);
  if (bytes.length > _maxSize) {
    throw ArgumentError('file is larger than the 50 MB limit');
  }
  final contentType = mime ?? _guessMime(name);
  final sha = sha256Hex(bytes);

  // Small file: single-shot upload / File kecil: upload sekali kirim.
  if (bytes.length < _threshold) {
    final fields = <String, String>{'expiry': expiry, 'sha': sha};
    if (maxDownloads != null) fields['maxDownloads'] = '$maxDownloads';
    final part = _multipart(fields, 'file', name, bytes, contentType);
    return _requestJson('POST', '/api/upload',
        body: part.body, contentType: part.contentType);
  }

  // Large file: 2 MB chunks, then finish / File besar: potongan 2 MB,
  // lalu finish.
  final uploadId = _randomHex(11); // 22 hex chars / 22 karakter hex
  final total = (bytes.length + _chunkSize - 1) ~/ _chunkSize;
  for (var i = 0; i < total; i++) {
    final start = i * _chunkSize;
    final end =
        start + _chunkSize > bytes.length ? bytes.length : start + _chunkSize;
    final fields = <String, String>{
      'uploadId': uploadId,
      'index': '$i',
      'total': '$total',
    };
    if (i == 0) {
      fields['sha'] = sha;
      fields['expiry'] = expiry;
      if (maxDownloads != null) fields['maxDownloads'] = '$maxDownloads';
    }
    final part = _multipart(fields, 'chunk', 'part-$i',
        bytes.sublist(start, end), 'application/octet-stream');
    final res = await _requestJson('POST', '/api/upload/chunk',
        body: part.body, contentType: part.contentType);
    // Server already has this file / Server sudah punya file ini.
    if (res['dedup'] == true) return res;
  }
  return _postJson('/api/upload/finish', <String, dynamic>{
    'uploadId': uploadId,
    'total': total,
    'name': name,
    'mime': contentType,
    'size': bytes.length,
    'sha': sha,
    'expiry': expiry,
    'maxDownloads': maxDownloads,
    'encrypted': false,
    'origMime': null,
    'origName': null,
  });
}

/// Downloads a file by [id] and returns its bytes; when [dest] is given
/// the bytes are also written to that path / Unduh file berdasarkan
/// [id] dan kembalikan bytes-nya; bila [dest] diisi, bytes juga ditulis
/// ke path itu.
Future<List<int>> download(String id, {String? dest}) async {
  final bytes =
      await _requestBytes('GET', '/f/${Uri.encodeComponent(id)}?raw=1');
  if (dest != null) {
    await File(dest).writeAsBytes(bytes);
  }
  return bytes;
}

/// Deletes a file using its `delete_token` / Hapus file pakai
/// `delete_token`-nya.
Future<Map<String, dynamic>> remove(String id, String token) =>
    _postJson('/api/delete', {'id': id, 'token': token});

/// Extends a file lifetime / Perpanjang masa berlaku file.
/// [expiry]: `5m`, `1h`, `1d`, `1mo` or `forever`.
Future<Map<String, dynamic>> extend(String id, String token, String expiry) {
  _validateExpiry(expiry);
  return _postJson(
      '/api/extend', {'id': id, 'token': token, 'expiry': expiry});
}

/// Combines 2-20 files into one album link / Gabungkan 2-20 file jadi
/// satu link album.
Future<Map<String, dynamic>> album(List<String> ids) {
  if (ids.length < 2 || ids.length > 20) {
    throw ArgumentError.value(ids, 'ids', 'album needs 2-20 file ids');
  }
  return _postJson('/api/album', {'ids': ids});
}

/// Reports a file / Laporkan file. [reason]: `spam`, `malware`,
/// `illegal`, `privacy` or `other`.
Future<Map<String, dynamic>> report(String id, String reason,
    [String note = '']) {
  if (!_reportReasons.contains(reason)) {
    throw ArgumentError.value(
        reason, 'reason', 'must be spam, malware, illegal, privacy or other');
  }
  return _postJson(
      '/api/report', {'id': id, 'reason': reason, 'note': note});
}

/// Checks service status / Cek status layanan.
/// Returns `{'ok': bool, 'checked_at': String}`.
Future<Map<String, dynamic>> health() => _requestJson('GET', '/api/health');
