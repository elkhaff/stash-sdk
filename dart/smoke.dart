import 'dart:convert';
import 'dart:io';
import 'lib/stashcc.dart' as stash;
Future<void> main() async {
  final h = await stash.health();
  if (h['ok'] != true) throw StateError('health not ok');
  final text = 'stash-sdk smoke dart ${DateTime.now().millisecondsSinceEpoch}';
  final res = await stash.uploadBytes(utf8.encode(text), 'smoke.txt', expiry: '5m');
  final id = res['id'] as String;
  final token = res['delete_token'] as String;
  try {
    final got = utf8.decode(await stash.download(id));
    if (got != text) throw StateError('download mismatch: $got');
    stdout.writeln('OK dart $id');
  } finally {
    await stash.remove(id, token);
  }
}
