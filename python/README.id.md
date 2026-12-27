# stashcc untuk Python

[English](README.md) · **Bahasa Indonesia**

Client Python untuk [stash.cc.cd](https://stash.cc.cd), stdlib saja (tanpa dependency). Upload biasa; enkripsi password client-side hanya di SDK JavaScript.

Dari [PyPI](https://pypi.org/project/stashcc/):

```bash
pip install stashcc
```

Atau dari source: clone repository ini lalu jalankan `pip install ./python`.

```python
import stashcc

res = stashcc.upload("foto.jpg", expiry="1d", max_downloads=3)
print(res["url"])           # https://f.stash.cc.cd/<id>
print(res["delete_token"])  # simpan, cuma muncul sekali

data = stashcc.download(res["id"])
stashcc.extend(res["id"], res["delete_token"], "1mo")
stashcc.remove(res["id"], res["delete_token"])
album = stashcc.album([id1, id2])
stashcc.report(res["id"], "spam", "catatan")
print(stashcc.health())
```

Masa berlaku: `5m`, `1h`, `1d`, `1mo`, `forever`. Batas unduhan: `1`, `3`, `10`. Maksimal 50 MB, otomatis chunked di atas 4 MB.

## Dukung

Kalau stash.cc.cd membantumu, pertimbangkan mendukung pengembangnya: [donasi via Penggemar](https://penggemar.id/elkaff_void/donate).

## Lisensi

MIT © 2026 elkhaff. Lihat [LICENSE](../LICENSE).
