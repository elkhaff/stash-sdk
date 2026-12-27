# stash-sdk

Official multi-language SDKs for [stash.cc.cd](https://stash.cc.cd) — free anonymous file sharing with no signup: upload up to 50 MB, get a short link, set expiry (5 minutes to forever) and download limits, group files into albums. Indonesian version: [README.id.md](README.id.md).

> This repository contains client SDKs only. The stash.cc.cd web service source is private.

## Languages

| Language | Folder | Install |
| --- | --- | --- |
| JavaScript (Node.js, Bun, browser) | [`javascript/`](javascript/) | `npm install stashcc` |
| Python | [`python/`](python/) | `pip install stashcc` |
| PHP | [`php/`](php/) | `composer require elkaff/stashcc` |
| Go | [`go/`](go/) | `go get github.com/elkhaff/stash-sdk/go` |
| Rust | [`rust/`](rust/) | `cargo add stashcc` |

JavaScript also works with Bun (`bun add stashcc`) and in the browser, and is the only client with client-side password encryption (AES-GCM, password never reaches the server). The other clients do plain uploads with the same expiry / download-limit / album / delete / extend / report / health API.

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

Per-language examples live in each folder's README. Full API docs: https://stash.cc.cd/docs · npm package: https://www.npmjs.com/package/stashcc

## Support

If stash.cc.cd helps you, consider supporting the developer: [donate via Penggemar](https://penggemar.id/elkaff_void/donate).

## License

MIT © 2026 elkaff. See [LICENSE](LICENSE).
