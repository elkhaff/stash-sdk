# stashcc for Dart

Dart client for [stash.cc.cd](https://stash.cc.cd) — free anonymous file sharing with no signup: upload up to 50 MB, get a short link, set expiry (5 minutes to forever) and download limits, group files into albums. Zero dependencies (`dart:io` + `dart:convert` only, SHA-256 is bundled as a pure-Dart implementation). Indonesian version: [README.id.md](README.id.md).

> Plain uploads only. Client-side password encryption (AES-GCM, password never reaches the server) is available in the [JavaScript SDK](../javascript/) only — this Dart client does not encrypt.

## Install

From [pub.dev](https://pub.dev/packages/stashcc):

```bash
dart pub add stashcc
```

Or use the Git dependency on this repository (the `dart/` folder) instead:

```yaml
dependencies:
  stashcc:
    git:
      url: https://github.com/elkhaff/stash-sdk.git
      path: dart
```

Or, from a local checkout:

```yaml
dependencies:
  stashcc:
    path: ../stash-sdk/dart
```

Requires Dart SDK >= 3.0.0. Note: it uses `dart:io`, so it runs on the Dart VM / Flutter mobile & desktop, not on the web.

## Quick start

```dart
import 'package:stashcc/stashcc.dart' as stash;

Future<void> main() async {
  final res = await stash.upload('photo.jpg', expiry: '1d', maxDownloads: 3);
  print(res['url']);           // https://f.stash.cc.cd/<id>
  print(res['delete_token']);  // keep it, shown only once

  final bytes = await stash.download(res['id'] as String);
  await stash.extend(res['id'] as String, res['delete_token'] as String, '1mo');
  await stash.remove(res['id'] as String, res['delete_token'] as String);
  final album = await stash.album(['<id1>', '<id2>']);
  await stash.report(res['id'] as String, 'spam', 'note');
  print(await stash.health()); // {ok: true, checked_at: ...}
}
```

Files >= 4 MB are uploaded automatically in 2 MB chunks. Expiry: `5m`, `1h`, `1d`, `1mo`, `forever`. Max downloads: `1`, `3`, `10` (omit for unlimited). Max file size 50 MB.

## API

All functions are top-level in `package:stashcc/stashcc.dart`, return `Future<Map<String, dynamic>>` (the decoded JSON response) unless noted, and throw `StashError` on a server error.

| Function | Description |
| --- | --- |
| `upload(path, {expiry = '1d', maxDownloads})` | Upload a file. Returns `id`, `url`, `dl`, `delete_token` (shown only once). |
| `uploadBytes(bytes, name, {expiry, maxDownloads, mime})` | Same as `upload`, from raw bytes. |
| `download(id, {dest})` | Download a file; returns `List<int>` bytes, also writes to `dest` when given. |
| `remove(id, token)` | Delete a file using its `delete_token`. |
| `extend(id, token, expiry)` | Extend a file's lifetime (`5m`/`1h`/`1d`/`1mo`/`forever`). |
| `album(ids)` | Combine 2-20 file ids into one album link. |
| `report(id, reason, [note])` | Report a file; reason: `spam`, `malware`, `illegal`, `privacy`, `other`. |
| `health()` | Service status: `{ok, checked_at}`. |

Full API docs: https://stash.cc.cd/docs

## Support

If stash.cc.cd helps you, consider supporting the developer: [donate via Penggemar](https://penggemar.id/elkaff_void/donate).

## License

MIT © 2026 elkhaff. See [LICENSE](../LICENSE).
