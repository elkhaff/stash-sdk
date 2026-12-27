# stashcc

**English** · [Bahasa Indonesia](README.id.md)

Official JavaScript SDK for [stash.cc.cd](https://stash.cc.cd) — free, anonymous, temporary file sharing with no sign-up and no API key. Upload a file, get a short expiring link, and share it anywhere. Zero dependencies, works in Node.js 18+ and the browser.

## Features

- **No account, no API key** — upload up to 50 MB per file, anonymously.
- **Expiring links** — 5 minutes, 1 hour, 1 day, 1 month, or forever.
- **Download limits** — auto-delete after 1, 3, or 10 downloads.
- **Automatic chunking** — files over 4 MB upload in 2 MB chunks with progress callbacks.
- **Deduplication** — identical files are detected by SHA-256 and never uploaded twice.
- **Client-side encryption** — optional password encryption (AES-GCM-256, PBKDF2-SHA256 with 600,000 iterations). The password never leaves your device.
- **Albums** — combine 2–20 files into one shareable link.
- **Resilient requests** — automatic retries with backoff on network errors, `429`, and `5xx`.
- **Zero dependencies** — plain JavaScript, CommonJS entry with ESM interop.

## Install

```bash
npm install stashcc
```

Also on GitHub Packages: `npm install @elkhaff/stashcc --registry=https://npm.pkg.github.com` (needs a GitHub token with `read:packages`).

## Quick start

CommonJS:

```js
const fs = require('node:fs');
const stash = require('stashcc');

async function main() {
	const buf = fs.readFileSync('./photo.jpg');
	const file = new File([buf], 'photo.jpg', { type: 'image/jpeg' });

	const result = await stash.upload(file, { expiry: '1mo', maxDownloads: 10 });
	console.log(result.url); // https://f.stash.cc.cd/<id>
	console.log(result.delete_token); // save it — shown only once
}

main();
```

ES modules:

```js
import stash from 'stashcc';

const result = await stash.upload(file, { expiry: '1d' });
```

In the browser, `file` usually comes from an `<input type="file">` element.

## Download

`download()` takes the **file ID**, not the full link. The ID is `result.id` from your upload, or the last path segment of a link like `https://f.stash.cc.cd/aB3xY9kLmZ`.

```js
const { blob, name, mime } = await stash.download('aB3xY9kLmZ');

// Node.js: save to disk
await fs.writeFile(name, Buffer.from(await blob.arrayBuffer()));
```

## Password encryption

Pass `password` on upload and the file is encrypted on your device before it is sent. The server only ever stores ciphertext, and the same password unlocks it on download — or on the stash.cc.cd preview page.

```js
const result = await stash.upload(file, { password: 'correct horse battery staple' });
const { blob } = await stash.download(result.id, { password: 'correct horse battery staple' });
```

A wrong password makes `download()` reject, so wrap it in `try/catch`.

## API

### `stash.upload(file, options?)`

| Option | Type | Description |
| --- | --- | --- |
| `expiry` | `'5m' \| '1h' \| '1d' \| '1mo' \| 'forever'` | When the file auto-deletes. Default `'1d'`. Permanent files over 20 MB are capped at 1 month. |
| `password` | `string` | Encrypt client-side before uploading. |
| `maxDownloads` | `1 \| 3 \| 10` | Auto-delete after this many downloads. |
| `onProgress` | `(percent: number) => void` | Chunked-upload progress, 0–100. |
| `signal` | `AbortSignal` | Cancel the upload. |

Returns `{ id, url, dl, preview, qr, name, size, mime, sha, encrypted, has_thumb, uploaded_at, expires_at, dedup, delete_token, max_downloads }`. `expires_at` is `null` for permanent files, `dedup` is `true` when the file already existed, and `delete_token` is shown only once — save it to delete or extend later.

### `stash.download(id, options?)`

Options: `password` (for encrypted files) and `signal`. Returns `{ blob, name, mime }`.

### `stash.remove(id, token)`

Delete a file with its `delete_token`. Returns `{ ok, deleted }`; `deleted: false` means another uploader still references the identical file.

### `stash.extend(id, token, expiry)`

Extend a file's lifetime (`'1h'`, `'1d'`, `'1mo'`, `'forever'`), counted from now; it can only lengthen. Returns `{ ok, changed, expires_at }`.

### `stash.album(ids)`

Combine 2–20 active files into one album link. Encrypted and download-limited files are excluded. Returns `{ ok, id, url, files, expires_at }`; the album lives until its earliest-expiring file.

### `stash.report(id, reason, note?)`

Report a file. `reason` is `'spam'`, `'malware'`, `'illegal'`, `'privacy'`, or `'other'`.

### `stash.health()`

Service status. Returns `{ ok, checked_at }`.

### `stash.encryptFile(file, password)` / `stash.decryptBuffer(buffer, password)`

Standalone encryption helpers using the same format as the website, without uploading.

```js
const { encryptFile, decryptBuffer } = require('stashcc');

const encrypted = await encryptFile(file, 'password'); // -> File
const original = await decryptBuffer(await encrypted.arrayBuffer(), 'password'); // -> ArrayBuffer
```

### `stash.BASE_URL`

The API base URL the SDK talks to: `'https://stash.cc.cd'`.

## Cancelling

```js
const controller = new AbortController();
stash.upload(file, { signal: controller.signal });
controller.abort();
```

## Error handling

Failures reject with an `Error` carrying the server `message` and an HTTP `status` property. Network errors, `429` (honouring `Retry-After`), and `5xx` responses are retried automatically up to 5 attempts. `400`, `413` (file too large), and `507` (storage full) fail immediately.

```js
try {
	await stash.upload(file);
} catch (err) {
	console.error(err.status, err.message);
}
```

## Limits

- 50 MB maximum per file, no sign-up required.
- A daily per-IP upload quota applies (500 MB/day).
- Permanent (`forever`) files larger than 20 MB are capped at 1 month.
- Albums hold 2–20 files; encrypted and download-limited files cannot join an album.

## Links

- Website: [stash.cc.cd](https://stash.cc.cd)
- API docs: [stash.cc.cd/docs](https://stash.cc.cd/docs)
- Source: [github.com/elkhaff/stash-sdk](https://github.com/elkhaff/stash-sdk/tree/main/javascript)

MIT © 2026 elkhaff

## Support

If stash.cc.cd helps you, consider supporting the developer: [donate via Penggemar](https://penggemar.id/elkaff_void/donate).

## License

MIT © 2026 elkhaff. See [LICENSE](../LICENSE).
