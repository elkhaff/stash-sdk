<?php
require __DIR__ . '/src/Stash.php';
use Elkaff\Stash\Stash;
$h = Stash::health();
if (empty($h['ok'])) { fwrite(STDERR, "health not ok\n"); exit(1); }
$text = 'stash-sdk smoke php ' . time();
$path = tempnam(sys_get_temp_dir(), 'stash-smoke-') . '.txt';
file_put_contents($path, $text);
$res = Stash::upload($path, '5m');
try {
    $got = Stash::download($res['id']);
    if ($got !== $text) { fwrite(STDERR, "download mismatch: $got\n"); exit(1); }
    echo 'OK php ' . $res['id'] . PHP_EOL;
} finally {
    Stash::remove($res['id'], $res['delete_token']);
    @unlink($path);
}
