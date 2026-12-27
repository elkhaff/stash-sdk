# stashcc for Python

**English** · [Bahasa Indonesia](README.id.md)

Python client for [stash.cc.cd](https://stash.cc.cd), standard library only (no dependencies). Plain uploads; client-side password encryption is JavaScript-SDK only.

From [PyPI](https://pypi.org/project/stashcc/):

```bash
pip install stashcc
```

Or from source: clone this repository and run `pip install ./python`.

```python
import stashcc

res = stashcc.upload("photo.jpg", expiry="1d", max_downloads=3)
print(res["url"])           # https://f.stash.cc.cd/<id>
print(res["delete_token"])  # keep it, shown only once

data = stashcc.download(res["id"])
stashcc.extend(res["id"], res["delete_token"], "1mo")
stashcc.remove(res["id"], res["delete_token"])
album = stashcc.album([id1, id2])
stashcc.report(res["id"], "spam", "note")
print(stashcc.health())
```

Expiry: `5m`, `1h`, `1d`, `1mo`, `forever`. Max downloads: `1`, `3`, `10`. Max file size 50 MB, chunked automatically above 4 MB.

## Support

If stash.cc.cd helps you, consider supporting the developer: [donate via Penggemar](https://penggemar.id/elkaff_void/donate).

## License

MIT © 2026 elkhaff. See [LICENSE](../LICENSE).
