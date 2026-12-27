# stashcc for PHP

**English** · [Bahasa Indonesia](README.id.md)

PHP client for [stash.cc.cd](https://stash.cc.cd) using curl (PHP >= 8.1). Plain uploads; client-side password encryption is JavaScript-SDK only.

```bash
composer require elkaff/stashcc
```

```php
<?php
require 'vendor/autoload.php';

use Elkaff\Stash\Stash;

$res = Stash::upload('photo.jpg', '1d', 3);
echo $res['url'];           // https://f.stash.cc.cd/<id>
echo $res['delete_token'];  // keep it, shown only once

$data = Stash::download($res['id']);
Stash::extend($res['id'], $res['delete_token'], '1mo');
Stash::remove($res['id'], $res['delete_token']);
$album = Stash::album([$id1, $id2]);
Stash::report($res['id'], 'spam', 'note');
print_r(Stash::health());
```

Expiry: `5m`, `1h`, `1d`, `1mo`, `forever`. Max downloads: `1`, `3`, `10`. Max file size 50 MB, chunked automatically above 4 MB.

## Support

If stash.cc.cd helps you, consider supporting the developer: [donate via Penggemar](https://penggemar.id/elkaff_void/donate).

## License

MIT © 2026 elkhaff. See [LICENSE](../LICENSE).
