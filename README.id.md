# stash-sdk

[English](README.md) · **Bahasa Indonesia**

[![Smoke tests](https://github.com/elkhaff/stash-sdk/actions/workflows/test.yml/badge.svg)](https://github.com/elkhaff/stash-sdk/actions/workflows/test.yml)

SDK resmi multi-bahasa untuk **[stash.cc.cd](https://stash.cc.cd)** — berbagi file sementara secara anonim dan gratis, tanpa daftar dan tanpa API key. Upload file sampai 50 MB, dapat tautan pendek yang bisa kedaluwarsa, atur batas unduhan, gabungkan file jadi album, lalu hapus atau perpanjang masa berlakunya dengan token pemilik.

> Repo ini hanya berisi client SDK. Source layanan web stash.cc.cd bersifat private.

## Fitur

- **Tanpa akun, tanpa API key** — langsung upload dan bagikan.
- **Tautan kedaluwarsa** — 5 menit, 1 jam, 1 hari, 1 bulan, atau selamanya.
- **Batas unduhan** — batasi file maksimal 1, 3, atau 10 kali unduh.
- **Album** — gabungkan 2–20 file jadi satu tautan album.
- **Kontrol pemilik** — hapus atau perpanjang file dengan `delete_token` (cuma muncul sekali, simpan baik-baik).
- **Upload chunked** — file 4 MB ke atas otomatis dikirim per potongan 2 MB, dengan deduplikasi SHA-256.
- **Enkripsi client-side (khusus JavaScript)** — enkripsi password AES-GCM, password tidak pernah sampai ke server. Client lain upload biasa dan menyatakannya apa adanya.

## Bahasa

<!-- smoke-status:start -->
| Bahasa | Folder | Install | Status |
| --- | --- | --- | --- |
| JavaScript (Node.js, Bun, browser) | [`javascript/`](javascript/) | `npm install stashcc` · `bun add stashcc` (juga GitHub Packages `@elkhaff/stashcc`) | ✅ Terbit di npm, smoke test lulus |
| Python | [`python/`](python/) | Dari source (rilis PyPI menyusul) | ✅ Smoke test lulus |
| PHP | [`php/`](php/) | Dari source (rilis Packagist menyusul) | ✅ Smoke test lulus |
| Go | [`go/`](go/) | `go get github.com/elkhaff/stash-sdk/go` | ✅ Smoke test lulus |
| Rust | [`rust/`](rust/) | `cargo add stashcc` (crates.io) | ❌ Smoke test gagal |
| Java | [`java/`](java/) | GitHub Packages (Maven) `cc.stash:stashcc:1.0.0` | ✅ Smoke test lulus |
| Kotlin | [`kotlin/`](kotlin/) | GitHub Packages (Maven) `cc.stash:stashcc-kotlin:1.0.0` | ✅ Smoke test lulus |
| C# | [`csharp/`](csharp/) | `dotnet add package stashcc` (NuGet, juga GitHub Packages) | ✅ Smoke test lulus |
| Ruby | [`ruby/`](ruby/) | GitHub Packages gem `stashcc` (rilis RubyGems.org menyusul) | ✅ Smoke test lulus |
| Dart | [`dart/`](dart/) | Dari source (rilis pub.dev menyusul) | ✅ Smoke test lulus |
| Swift | [`swift/`](swift/) | SwiftPM dari repo GitHub ini | ✅ Smoke test lulus |
| C++ | [`cpp/`](cpp/) | Dari source (CMake / FetchContent) | ✅ Smoke test lulus |
| Elixir | [`elixir/`](elixir/) | Git dependency (rilis Hex menyusul) | ✅ Smoke test lulus |
<!-- smoke-status:end -->

Setiap folder punya README sendiri berbahasa Inggris dulu, lalu Indonesia (`README.id.md`), berisi cara install, quick start, dan API lengkap bahasa itu.

## Smoke test

Setiap client bahasa punya smoke test (cek health, upload file teks kecil expiry 5 menit, download balik, hapus) yang jalan di GitHub Actions setiap push: [`.github/workflows/test.yml`](.github/workflows/test.yml). Kolom Status di atas diperbarui otomatis oleh workflow itu — ✅ kalau smoke test bahasa itu lulus, ❌ kalau gagal — dan hanya di-commit saat statusnya benar-benar berubah.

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
  console.log(res.delete_token); // simpan, cuma muncul sekali
}
main();
```

## Ringkasan API

Semua client menyediakan operasi yang sama (nama mengikuti konvensi tiap bahasa):

| Operasi | Deskripsi |
| --- | --- |
| `upload` | Upload file dengan `expiry` (`5m` \| `1h` \| `1d` \| `1mo` \| `forever`) dan `maxDownloads` opsional (`1` \| `3` \| `10`). Mengembalikan `id`, `url`, `dl`, `delete_token`. |
| `download` | Unduh file berdasarkan id sebagai bytes. |
| `remove` | Hapus file dengan `delete_token`-nya. |
| `extend` | Perpanjang masa berlaku file dengan `delete_token`-nya. |
| `album` | Gabungkan 2–20 id file jadi tautan album. |
| `report` | Laporkan file (`spam` \| `malware` \| `illegal` \| `privacy` \| `other`). |
| `health` | Cek status layanan: `{ ok, checked_at }`. |

Dokumentasi API lengkap: https://stash.cc.cd/docs · Paket npm: https://www.npmjs.com/package/stashcc

## Support

Kalau stash.cc.cd membantumu, pertimbangkan mendukung developer-nya: [donate via Penggemar](https://penggemar.id/elkaff_void/donate).

## Lisensi

MIT © 2026 elkhaff. Lihat [LICENSE](LICENSE).
