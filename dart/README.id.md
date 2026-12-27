# stashcc untuk Dart

Client Dart untuk [stash.cc.cd](https://stash.cc.cd) — berbagi file anonim gratis tanpa daftar: upload sampai 50 MB, dapat link pendek, atur masa berlaku (5 menit sampai selamanya) dan batas unduhan, gabungkan file jadi album. Tanpa dependency (hanya `dart:io` + `dart:convert`, SHA-256 sudah bawaan sebagai implementasi Dart murni). Versi Inggris: [README.md](README.md).

> Upload biasa saja. Enkripsi password client-side (AES-GCM, password tidak pernah sampai ke server) hanya tersedia di [SDK JavaScript](../javascript/) — client Dart ini tidak mengenkripsi.

## Install

Dari [pub.dev](https://pub.dev/packages/stashcc):

```bash
dart pub add stashcc
```

Atau pakai dependency Git ke repo ini (folder `dart/`):

```yaml
dependencies:
  stashcc:
    git:
      url: https://github.com/elkhaff/stash-sdk.git
      path: dart
```

Atau dari checkout lokal:

```yaml
dependencies:
  stashcc:
    path: ../stash-sdk/dart
```

Butuh Dart SDK >= 3.0.0. Catatan: memakai `dart:io`, jadi jalan di Dart VM / Flutter mobile & desktop, bukan di web.

## Mulai cepat

```dart
import 'package:stashcc/stashcc.dart' as stash;

Future<void> main() async {
  final res = await stash.upload('photo.jpg', expiry: '1d', maxDownloads: 3);
  print(res['url']);           // https://f.stash.cc.cd/<id>
  print(res['delete_token']);  // simpan, cuma muncul sekali

  final bytes = await stash.download(res['id'] as String);
  await stash.extend(res['id'] as String, res['delete_token'] as String, '1mo');
  await stash.remove(res['id'] as String, res['delete_token'] as String);
  final album = await stash.album(['<id1>', '<id2>']);
  await stash.report(res['id'] as String, 'spam', 'catatan');
  print(await stash.health()); // {ok: true, checked_at: ...}
}
```

File >= 4 MB otomatis diupload per potongan 2 MB. Masa berlaku: `5m`, `1h`, `1d`, `1mo`, `forever`. Maks unduhan: `1`, `3`, `10` (kosongkan untuk tanpa batas). Ukuran file maks 50 MB.

## API

Semua fungsi top-level di `package:stashcc/stashcc.dart`, mengembalikan `Future<Map<String, dynamic>>` (respons JSON ter-decode) kecuali disebutkan lain, dan melempar `StashError` saat server mengembalikan error.

| Fungsi | Deskripsi |
| --- | --- |
| `upload(path, {expiry = '1d', maxDownloads})` | Upload file. Mengembalikan `id`, `url`, `dl`, `delete_token` (cuma muncul sekali). |
| `uploadBytes(bytes, name, {expiry, maxDownloads, mime})` | Sama seperti `upload`, dari bytes mentah. |
| `download(id, {dest})` | Unduh file; mengembalikan bytes `List<int>`, juga ditulis ke `dest` bila diisi. |
| `remove(id, token)` | Hapus file pakai `delete_token`-nya. |
| `extend(id, token, expiry)` | Perpanjang masa berlaku file (`5m`/`1h`/`1d`/`1mo`/`forever`). |
| `album(ids)` | Gabungkan 2-20 id file jadi satu link album. |
| `report(id, reason, [note])` | Laporkan file; reason: `spam`, `malware`, `illegal`, `privacy`, `other`. |
| `health()` | Status layanan: `{ok, checked_at}`. |

Dokumentasi API lengkap: https://stash.cc.cd/docs

## Dukungan

Kalau stash.cc.cd membantu kamu, pertimbangkan mendukung pengembangnya: [donasi via Penggemar](https://penggemar.id/elkaff_void/donate).

## Lisensi

MIT © 2026 elkhaff. Lihat [LICENSE](../LICENSE).
