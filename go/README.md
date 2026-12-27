# stashcc for Go

**English** · [Bahasa Indonesia](README.id.md)

Go client for [stash.cc.cd](https://stash.cc.cd), standard library only. Plain uploads; client-side password encryption is JavaScript-SDK only.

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
	res, err := stash.Upload("photo.jpg", "1d", 3)
	if err != nil { panic(err) }
	fmt.Println(res.URL)         // https://f.stash.cc.cd/<id>
	fmt.Println(res.DeleteToken) // keep it, shown only once

	data, _ := stash.Download(res.ID)
	_ = data
	stash.Extend(res.ID, res.DeleteToken, "1mo")
	stash.Remove(res.ID, res.DeleteToken)
	album, _ := stash.Album([]string{id1, id2})
	_ = album
	stash.Report(res.ID, "spam", "note")
	fmt.Println(stash.Health())
}
```

Expiry: `5m`, `1h`, `1d`, `1mo`, `forever`. Max downloads: `0` = unlimited, or `1`, `3`, `10`. Max file size 50 MB, chunked automatically above 4 MB.

## Support

If stash.cc.cd helps you, consider supporting the developer: [donate via Penggemar](https://penggemar.id/elkaff_void/donate).

## License

MIT © 2026 elkhaff. See [LICENSE](../LICENSE).
