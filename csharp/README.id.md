# stashcc untuk C#

Client C# untuk [stash.cc.cd](https://stash.cc.cd) — berbagi file anonim gratis tanpa daftar: upload hingga 50 MB, dapat tautan pendek, atur masa berlaku (5 menit sampai selamanya) dan batas unduhan, gabungkan file jadi album. Dibangun dengan `HttpClient` + `System.Text.Json` (.NET 8), tanpa paket tambahan. English: [README.md](README.md).

## Instalasi

Terbit di [NuGet](https://www.nuget.org/packages/stashcc):

```bash
dotnet add package stashcc
```

Juga ada di GitHub Packages (butuh token GitHub dengan `read:packages`):

```bash
dotnet add package stashcc --source https://nuget.pkg.github.com/elkhaff/index.json
```

Atau pakai dari source: clone repository-nya lalu tambahkan project reference (`dotnet add reference path/to/stash-sdk/csharp/stashcc.csproj`), atau salin [`Stash.cs`](Stash.cs) langsung ke proyekmu; isinya satu file mandiri.

## Mulai cepat

```csharp
using StashCc;

using var stash = new StashClient();

var res = await stash.UploadAsync("foto.jpg", expiry: "1d", maxDownloads: 3);
Console.WriteLine(res.GetProperty("url").GetString());          // https://f.stash.cc.cd/<id>
Console.WriteLine(res.GetProperty("delete_token").GetString()); // simpan, cuma muncul sekali

string id = res.GetProperty("id").GetString()!;
string token = res.GetProperty("delete_token").GetString()!;

byte[] data = await stash.DownloadAsync(id);        // atau DownloadAsync(id, "foto.jpg") sekalian disimpan
await stash.ExtendAsync(id, token, "1mo");
await stash.RemoveAsync(id, token);
var album = await stash.AlbumAsync(new[] { id1, id2 });
await stash.ReportAsync(id, "spam", "catatan");
Console.WriteLine(await stash.HealthAsync());       // { "ok": true, "checked_at": "..." }
```

Error dari server melempar `StashException` (dengan `StatusCode` bila ada).

## API

Semua method bersifat async di `StashClient` dan menerima `CancellationToken` opsional. Respons JSON dikembalikan sebagai `JsonElement`, persis seperti yang dikirim server.

| Method | Deskripsi | Hasil |
| --- | --- | --- |
| `UploadAsync(path, expiry = "1d", maxDownloads = null)` | Upload file (maks 50 MB; otomatis chunked mulai 4 MB). Ada juga overload `byte[]` + nama file. | `JsonElement` berisi `id`, `url`, `dl`, `delete_token` |
| `DownloadAsync(id, dest = null)` | Unduh file; sekalian ditulis ke `dest` bila diisi. | `byte[]` |
| `RemoveAsync(id, token)` | Hapus file pakai `delete_token`-nya. | `JsonElement` |
| `ExtendAsync(id, token, expiry)` | Perpanjang masa berlaku file. | `JsonElement` |
| `AlbumAsync(ids)` | Gabungkan 2–20 file jadi satu tautan album. | `JsonElement` |
| `ReportAsync(id, reason, note = "")` | Laporkan file. Alasan: `spam`, `malware`, `illegal`, `privacy`, `other`. | `JsonElement` |
| `HealthAsync()` | Cek status layanan. | `JsonElement` berisi `ok`, `checked_at` |

Masa berlaku: `5m`, `1h`, `1d`, `1mo`, `forever`. Batas unduhan: `1`, `3`, `10`, atau `null` untuk tanpa batas. Ukuran file maksimal 50 MB.

## Catatan enkripsi

Client ini hanya upload biasa. Enkripsi password client-side (AES-GCM, password tidak pernah sampai ke server) hanya tersedia di SDK JavaScript — file yang diupload dari C# tidak terenkripsi.

## Dukung

Kalau stash.cc.cd membantumu, pertimbangkan mendukung pengembangnya: [donasi via Penggemar](https://penggemar.id/elkaff_void/donate).

## Lisensi

MIT © 2026 elkhaff. Lihat [LICENSE](../LICENSE).
