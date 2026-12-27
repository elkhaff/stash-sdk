# stash-sdk

**English** · [Bahasa Indonesia](README.id.md)

[![Smoke tests](https://github.com/elkhaff/stash-sdk/actions/workflows/test.yml/badge.svg)](https://github.com/elkhaff/stash-sdk/actions/workflows/test.yml)

Official multi-language SDKs for **[stash.cc.cd](https://stash.cc.cd)** — free, anonymous, temporary file sharing with no sign-up and no API key. Upload a file up to 50 MB, get a short expiring link, set download limits, group files into albums, and delete or extend them with an owner token.

> This repository contains client SDKs only. The stash.cc.cd web service source is private.

## Features

- **No account, no API key** — upload and share immediately.
- **Expiring links** — 5 minutes, 1 hour, 1 day, 1 month, or forever.
- **Download limits** — cap a file at 1, 3, or 10 downloads.
- **Albums** — combine 2–20 files into one shareable album link.
- **Owner controls** — delete or extend a file with its `delete_token` (shown only once, keep it safe).
- **Chunked uploads** — files of 4 MB and up are sent in 2 MB chunks automatically, with SHA-256 deduplication.
- **Client-side encryption (JavaScript only)** — AES-GCM password encryption where the password never reaches the server. Other clients do plain uploads and say so honestly.

## Languages

<!-- smoke-status:start -->
| Language | Folder | Install | Status |
| --- | --- | --- | --- |
| JavaScript (Node.js, Bun, browser) | [`javascript/`](javascript/) | `npm install stashcc` · `bun add stashcc` (also GitHub Packages `@elkhaff/stashcc`) | ✅ Published on npm, smoke test passed |
| Python | [`python/`](python/) | From source (PyPI release pending) | ✅ Smoke test passed |
| PHP | [`php/`](php/) | From source (Packagist release pending) | ✅ Smoke test passed |
| Go | [`go/`](go/) | `go get github.com/elkhaff/stash-sdk/go` | ✅ Smoke test passed |
| Rust | [`rust/`](rust/) | `cargo add stashcc` (crates.io) | ❌ Smoke test failing |
| Java | [`java/`](java/) | GitHub Packages (Maven) `cc.stash:stashcc:1.0.0` | ✅ Smoke test passed |
| Kotlin | [`kotlin/`](kotlin/) | GitHub Packages (Maven) `cc.stash:stashcc-kotlin:1.0.0` | ✅ Smoke test passed |
| C# | [`csharp/`](csharp/) | `dotnet add package stashcc` (NuGet, also GitHub Packages) | ✅ Smoke test passed |
| Ruby | [`ruby/`](ruby/) | GitHub Packages gem `stashcc` (RubyGems.org release pending) | ✅ Smoke test passed |
| Dart | [`dart/`](dart/) | From source (pub.dev release pending) | ✅ Smoke test passed |
| Swift | [`swift/`](swift/) | SwiftPM from this GitHub repository | ✅ Smoke test passed |
| C++ | [`cpp/`](cpp/) | From source (CMake / FetchContent) | ✅ Smoke test passed |
| Elixir | [`elixir/`](elixir/) | Git dependency (Hex release pending) | ✅ Smoke test passed |
<!-- smoke-status:end -->

Every folder has its own README in English first, then Indonesian (`README.id.md`), with installation, a quick start, and the full API for that language.

## Smoke tests

Every language client has a smoke test (health check, upload a small text file with 5-minute expiry, download it back, delete it) that runs in GitHub Actions on every push: [`.github/workflows/test.yml`](.github/workflows/test.yml). The Status column above is updated automatically by that workflow — ✅ when a language's smoke test passes, ❌ when it fails — and only committed when a status actually changes.

## Quick start (JavaScript)

```bash
npm install stashcc
```

```js
const stash = require('stashcc');
const fs = require('fs');

async function main() {
  const file = new File([fs.readFileSync('photo.jpg')], 'photo.jpg', { type: 'image/jpeg' });
  const res = await stash.upload(file, { expiry: '1d', maxDownloads: 3 });
  console.log(res.url);          // https://f.stash.cc.cd/<id>
  console.log(res.delete_token); // keep it, shown only once
}
main();
```

## API at a glance

Every client exposes the same operations (names follow each language's conventions):

| Operation | Description |
| --- | --- |
| `upload` | Upload a file with `expiry` (`5m` \| `1h` \| `1d` \| `1mo` \| `forever`) and optional `maxDownloads` (`1` \| `3` \| `10`). Returns `id`, `url`, `dl`, `delete_token`. |
| `download` | Download a file by id as bytes. |
| `remove` | Delete a file with its `delete_token`. |
| `extend` | Extend a file's lifetime with its `delete_token`. |
| `album` | Combine 2–20 file ids into an album link. |
| `report` | Report a file (`spam` \| `malware` \| `illegal` \| `privacy` \| `other`). |
| `health` | Check service status: `{ ok, checked_at }`. |

Full API documentation: https://stash.cc.cd/docs · npm package: https://www.npmjs.com/package/stashcc

## Support

If stash.cc.cd helps you, consider supporting the developer: [donate via Penggemar](https://penggemar.id/elkaff_void/donate).

## License

MIT © 2026 elkhaff. See [LICENSE](LICENSE).
