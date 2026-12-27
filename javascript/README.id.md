# stashcc

[English](README.md) · **Bahasa Indonesia**

Buat upload & download file ke [stash.cc.cd](https://stash.cc.cd) langsung dari kode, tanpa perlu bikin request HTTP manual satu-satu. File besar otomatis kepecah, otomatis diulang kalau gagal, dan gak upload dua kali kalau file-nya sama persis.

## Install

```bash
npm install stashcc
```

Juga ada di GitHub Packages: `npm install @elkhaff/stashcc --registry=https://npm.pkg.github.com` (butuh token GitHub dengan `read:packages`).

## Upload

```js
const fs = require('node:fs');
const stash = require('stashcc');

async function main() {
	const buf = fs.readFileSync('./foto.jpg');
	const file = new File([buf], 'foto.jpg', { type: 'image/jpeg' });

	const result = await stash.upload(file, { expiry: '1mo', maxDownloads: 10 });
	console.log(result.url); // https://f.stash.cc.cd/<id>
	console.log(result.delete_token); // simpan, cuma muncul sekali
}

main();
```

Di browser, `file` biasanya diambil dari `<input type="file">` dan contohnya tinggal dibungkus fungsi `async` yang sama.

Udah, segitu doang. `result.url` itu link yang bisa langsung dibagikan.

Satu hal yang perlu diinget: ada juga `result.id` di dalam `result` itu — semacam kode unik buat file yang barusan diupload (contoh: `"aB3xY9kLmZ"`). Simpen aja kalau nanti kamu mau download filenya lagi lewat kode, bukan cuma lewat link di browser.

> Kalau di browser, `file` biasanya diambil dari `<input type="file">`. Kalau di Node.js, baca dulu dari disk:
> ```js
> const buf = await fs.readFile('./foto.jpg');
> const file = new File([buf], 'foto.jpg', { type: 'image/jpeg' });
> ```

## Download

Bagian ini yang paling sering bikin orang bingung: `download()` minta **ID file**, bukan link lengkapnya. Dari mana dapetnya?

- File yang baru aja kamu upload sendiri → pakai `result.id` dari langkah upload tadi.
- File dari link yang dikasih orang lain, misal `https://f.stash.cc.cd/aB3xY9kLmZ` → ID-nya itu bagian terakhir link-nya, jadi tinggal ambil `aB3xY9kLmZ`-nya aja.

```js
async function main() {
	const { blob, name } = await stash.download('aB3xY9kLmZ');
}

main();
```

Mau disimpen ke disk (Node.js)?

```js
await fs.writeFile(name, Buffer.from(await blob.arrayBuffer()));
```

## Enkripsi pakai password

Tinggal tambahin `password` pas upload. File-nya dienkripsi di komputer kamu sendiri sebelum dikirim, jadi password-nya beneran gak pernah nyampe ke server.

```js
const result = await stash.upload(file, { password: 'rahasia123' });
```

Buat bukanya lagi, isi password yang sama pas download:

```js
const { blob } = await stash.download(result.id, { password: 'rahasia123' });
```

Kalau passwordnya salah, ya `download()` bakal gagal — tinggal `try/catch` aja.

## Contoh dari nol sampai selesai

```js
const stash = require('stashcc');
const fs = require('node:fs/promises');

async function main() {
	const buf = await fs.readFile('./laporan.pdf');
	const file = new File([buf], 'laporan.pdf', { type: 'application/pdf' });

	const result = await stash.upload(file, { expiry: '1d' });
	console.log('sudah diupload:', result.url);

	// download lagi pake ID yang barusan didapat
	const { blob } = await stash.download(result.id);
	await fs.writeFile('laporan-lagi.pdf', Buffer.from(await blob.arrayBuffer()));
}

main();
```

## Batalin upload yang lagi jalan

```js
const c = new AbortController();
stash.upload(file, { signal: c.signal });

c.abort(); // batalin
```

## Semua opsi

**`stash.upload(file, options)`**

- `expiry` — kapan file dihapus otomatis: `'5m'`, `'1h'`, `'1d'`, `'1mo'`, atau `'forever'`. Default `'1d'`.
- `password` — isi kalau mau dienkripsi.
- `onProgress` — dipanggil tiap progress berubah, contoh: `(persen) => console.log(persen)`.
- `maxDownloads` — `1`, `3`, atau `10`. File otomatis dihapus setelah diunduh sebanyak itu lewat `?dl=1`.
- `signal` — `AbortSignal` buat batalin.

Balikin: `delete_token` (simpan, cuma muncul sekali), `max_downloads`, `id`, `url`, `dl`, `preview`, `qr` (gambar PNG), `name`, `size`, `mime`, `sha`, `encrypted`, `has_thumb`, `uploaded_at`, `expires_at` (`null` kalau permanen), dan `dedup` (`true` kalau file-nya udah pernah diupload, jadi gak diupload ulang).

Kalau gagal, errornya punya `message` dari server dan `status` HTTP-nya. Yang otomatis diulang sampai 5 kali: koneksi putus, `429` (nunggu sesuai `Retry-After`), dan `5xx`. Yang langsung gagal tanpa diulang: `400`, `413`, dan `507` (penyimpanan server lagi penuh).

**`stash.remove(id, token)`** — hapus file pakai `delete_token` dari hasil upload. Balikin `{ ok, deleted }`; `deleted: false` artinya file masih dipakai pengunggah lain yang upload file identik.

**`stash.extend(id, token, expiry)`** — perpanjang masa berlaku (`'1h'`, `'1d'`, `'1mo'`, `'forever'`). Dihitung dari sekarang dan cuma bisa memperpanjang. Balikin `{ ok, changed, expires_at }`.

**`stash.download(id, options)`**

- `password` — isi kalau file-nya dipassword.
- `signal` — `AbortSignal` buat batalin.

Balikin: `blob`, `name`, `mime`.

**`stash.album(ids)`** — gabungkan 2 sampai 20 file aktif jadi satu tautan album. File terenkripsi dan file berbatas unduhan tidak ikut. Balikin `{ ok, id, url, files, expires_at }`, album berlaku sampai file paling cepat kedaluwarsa.

**`stash.report(id, reason, note?)`** — laporkan file bermasalah. `reason`: `'spam'`, `'malware'`, `'illegal'`, `'privacy'`, atau `'other'`.

**`stash.health()`** — status layanan. Balikin `{ ok, checked_at }`.

**`stash.BASE_URL`** — konstanta alamat API yang dipakai SDK: `'https://stash.cc.cd'`. Berguna kalau mau bikin request manual ke endpoint yang sama.

## Enkripsi/dekripsi doang (tanpa upload)

```js
const { encryptFile, decryptBuffer } = require('stashcc');

const terenkripsi = await encryptFile(file, 'password'); // -> File
const asli = await decryptBuffer(await terenkripsi.arrayBuffer(), 'password'); // -> ArrayBuffer
```

## Dukung

Kalau stash.cc.cd membantumu, pertimbangkan mendukung pengembangnya: [donasi via Penggemar](https://penggemar.id/elkaff_void/donate).

## Lisensi

MIT © 2026 elkhaff. Lihat [LICENSE](../LICENSE).
