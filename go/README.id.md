# stashcc untuk Go

[English](README.md) · **Bahasa Indonesia**

Client Go untuk [stash.cc.cd](https://stash.cc.cd), stdlib saja. Upload biasa; enkripsi password client-side hanya di SDK JavaScript.

```bash
go get github.com/elkhaff/stash-sdk/go
```

```go
package main

import (
	"fmt"
	stash "github.com/elkhaff/stash-sdk/go"
)

func main() {
	res, err := stash.Upload("foto.jpg", "1d", 3)
	if err != nil { panic(err) }
	fmt.Println(res.URL)         // https://f.stash.cc.cd/<id>
	fmt.Println(res.DeleteToken) // simpan, cuma muncul sekali

	data, _ := stash.Download(res.ID)
	_ = data
	stash.Extend(res.ID, res.DeleteToken, "1mo")
	stash.Remove(res.ID, res.DeleteToken)
	album, _ := stash.Album([]string{id1, id2})
	_ = album
	stash.Report(res.ID, "spam", "catatan")
	fmt.Println(stash.Health())
}
```

Masa berlaku: `5m`, `1h`, `1d`, `1mo`, `forever`. Batas unduhan: `0` = tanpa batas, atau `1`, `3`, `10`. Maksimal 50 MB, otomatis chunked di atas 4 MB.

## Dukung

Kalau stash.cc.cd membantumu, pertimbangkan mendukung pengembangnya: [donasi via Penggemar](https://penggemar.id/elkaff_void/donate).

## Lisensi

MIT © 2026 elkhaff. Lihat [LICENSE](../LICENSE).
