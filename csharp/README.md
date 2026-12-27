# stashcc for C#

C# client for [stash.cc.cd](https://stash.cc.cd) — free anonymous file sharing with no signup: upload up to 50 MB, get a short link, set expiry (5 minutes to forever) and download limits, group files into albums. Built on `HttpClient` + `System.Text.Json` (.NET 8), no extra packages. Indonesian: [README.id.md](README.id.md).

## Install

Published on [NuGet](https://www.nuget.org/packages/stashcc):

```bash
dotnet add package stashcc
```

Also on GitHub Packages (needs a GitHub token with `read:packages`):

```bash
dotnet add package stashcc --source https://nuget.pkg.github.com/elkhaff/index.json
```

Or use it from source: clone the repository and add a project reference (`dotnet add reference path/to/stash-sdk/csharp/stashcc.csproj`), or copy [`Stash.cs`](Stash.cs) straight into your own project; it is a single self-contained file.

## Quick start

```csharp
using StashCc;

using var stash = new StashClient();

var res = await stash.UploadAsync("photo.jpg", expiry: "1d", maxDownloads: 3);
Console.WriteLine(res.GetProperty("url").GetString());          // https://f.stash.cc.cd/<id>
Console.WriteLine(res.GetProperty("delete_token").GetString()); // keep it, shown only once

string id = res.GetProperty("id").GetString()!;
string token = res.GetProperty("delete_token").GetString()!;

byte[] data = await stash.DownloadAsync(id);        // or DownloadAsync(id, "photo.jpg") to also save it
await stash.ExtendAsync(id, token, "1mo");
await stash.RemoveAsync(id, token);
var album = await stash.AlbumAsync(new[] { id1, id2 });
await stash.ReportAsync(id, "spam", "note");
Console.WriteLine(await stash.HealthAsync());       // { "ok": true, "checked_at": "..." }
```

Server errors throw `StashException` (with `StatusCode` when available).

## API

All methods are async on `StashClient` and accept an optional `CancellationToken`. JSON responses are returned as `JsonElement`, exactly as the server sends them.

| Method | Description | Returns |
| --- | --- | --- |
| `UploadAsync(path, expiry = "1d", maxDownloads = null)` | Upload a file (max 50 MB; chunked automatically from 4 MB up). A `byte[]` + file name overload exists too. | `JsonElement` with `id`, `url`, `dl`, `delete_token` |
| `DownloadAsync(id, dest = null)` | Download a file; also writes it to `dest` when given. | `byte[]` |
| `RemoveAsync(id, token)` | Delete a file with its `delete_token`. | `JsonElement` |
| `ExtendAsync(id, token, expiry)` | Extend a file's lifetime. | `JsonElement` |
| `AlbumAsync(ids)` | Combine 2–20 files into one album link. | `JsonElement` |
| `ReportAsync(id, reason, note = "")` | Report a file. Reason: `spam`, `malware`, `illegal`, `privacy`, `other`. | `JsonElement` |
| `HealthAsync()` | Check service status. | `JsonElement` with `ok`, `checked_at` |

Expiry: `5m`, `1h`, `1d`, `1mo`, `forever`. Max downloads: `1`, `3`, `10`, or `null` for unlimited. Max file size 50 MB.

## Encryption note

This client does plain uploads only. Client-side password encryption (AES-GCM, password never reaches the server) is available in the JavaScript SDK only — files uploaded from C# are not encrypted.

## Support

If stash.cc.cd helps you, consider supporting the developer: [donate via Penggemar](https://penggemar.id/elkaff_void/donate).

## License

MIT © 2026 elkhaff. See [LICENSE](../LICENSE).
