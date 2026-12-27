# stash-sdk

SDK resmi multi-bahasa untuk [stash.cc.cd](https://stash.cc.cd) — berbagi file anonim gratis tanpa daftar: upload sampai 50 MB, dapat tautan pendek, atur masa berlaku (5 menit sampai selamanya) dan batas unduhan, gabungkan file jadi album. Versi Inggris: [README.md](README.md).

> Repo ini hanya berisi client SDK. Source layanan web stash.cc.cd bersifat private.

## Bahasa

| Bahasa | Folder | Install |
| --- | --- | --- |
| JavaScript (Node.js, Bun, browser) | [`javascript/`](javascript/) | `npm install stashcc` |
| Python | [`python/`](python/) | `pip install stashcc` |
| PHP | [`php/`](php/) | `composer require elkaff/stashcc` |
| Go | [`go/`](go/) | `go get github.com/elkhaff/stash-sdk/go` |
| Rust | [`rust/`](rust/) | `cargo add stashcc` |

JavaScript juga jalan di Bun (`bun add stashcc`) dan browser, dan satu-satunya client dengan enkripsi password client-side (AES-GCM, password tidak pernah sampai server). Client lain upload biasa dengan API yang sama: expiry / batas unduhan / album / hapus / perpanjang / lapor / health.

## Mulai cepat (JavaScript)

```bash
npm install stashcc
```

```js
const stash = require('stashcc');
const fs = require('fs');

async function main() {
  const file = new File([fs.readFileSync('foto.jpg')], 'foto.jpg', { type: 'image/jpeg' });
  const res = await stash.upload(file, { expiry: '1d', maxDownloads: 3 });
  console.log(res.url);          // https://f.stash.cc.cd/<id>
  console.log(res.delete_token); // simpan, cuma muncul sekali
}
main();
```

Contoh tiap bahasa ada di README foldernya. Dokumentasi API lengkap: https://stash.cc.cd/docs · Paket npm: https://www.npmjs.com/package/stashcc

## Dukung

Kalau stash.cc.cd membantumu, pertimbangkan mendukung pengembangnya: [donasi via Penggemar](https://penggemar.id/elkaff_void/donate).

## Lisensi

MIT © 2026 elkaff. Lihat [LICENSE](LICENSE).
