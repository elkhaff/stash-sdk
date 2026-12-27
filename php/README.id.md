# stashcc untuk PHP

[English](README.md) · **Bahasa Indonesia**

Client PHP untuk [stash.cc.cd](https://stash.cc.cd) memakai curl (PHP >= 8.1). Upload biasa; enkripsi password client-side hanya di SDK JavaScript.

```bash
composer require elkaff/stashcc
```

```php
<?php
require 'vendor/autoload.php';

use Elkaff\Stash\Stash;

$res = Stash::upload('foto.jpg', '1d', 3);
echo $res['url'];           // https://f.stash.cc.cd/<id>
echo $res['delete_token'];  // simpan, cuma muncul sekali

$data = Stash::download($res['id']);
Stash::extend($res['id'], $res['delete_token'], '1mo');
Stash::remove($res['id'], $res['delete_token']);
$album = Stash::album([$id1, $id2]);
Stash::report($res['id'], 'spam', 'catatan');
print_r(Stash::health());
```

Masa berlaku: `5m`, `1h`, `1d`, `1mo`, `forever`. Batas unduhan: `1`, `3`, `10`. Maksimal 50 MB, otomatis chunked di atas 4 MB.

## Dukung

Kalau stash.cc.cd membantumu, pertimbangkan mendukung pengembangnya: [donasi via Penggemar](https://penggemar.id/elkaff_void/donate).

## Lisensi

MIT © 2026 elkhaff. Lihat [LICENSE](../LICENSE).
