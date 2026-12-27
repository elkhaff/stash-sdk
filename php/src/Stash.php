<?php
declare(strict_types=1);

namespace Elkaff\Stash;

/**
 * Client PHP untuk stash.cc.cd (curl). Upload biasa; enkripsi client-side
 * hanya ada di SDK JavaScript.
 * PHP client for stash.cc.cd (curl). Plain uploads; client-side encryption
 * is JavaScript-SDK only.
 */
final class Stash
{
    public const BASE_URL = 'https://stash.cc.cd';
    private const CHUNK = 2 * 1024 * 1024;
    private const THRESHOLD = 4 * 1024 * 1024;

    /** @throws \RuntimeException */
    private static function request(string $path, mixed $body = null, array $headers = []): array
    {
        $ch = curl_init(self::BASE_URL . $path);
        curl_setopt_array($ch, [
            CURLOPT_RETURNTRANSFER => true, CURLOPT_FOLLOWLOCATION => true, CURLOPT_MAXREDIRS => 5,
            CURLOPT_TIMEOUT => 180,
            CURLOPT_HTTPHEADER => $headers,
            CURLOPT_USERAGENT => 'stashcc-php/1.0',
        ]);
        if ($body !== null) {
            curl_setopt($ch, CURLOPT_POST, true);
            curl_setopt($ch, CURLOPT_POSTFIELDS, $body);
        }
        $raw = curl_exec($ch);
        $status = curl_getinfo($ch, CURLINFO_RESPONSE_CODE);
        if ($raw === false) {
            throw new \RuntimeException('stash request failed: ' . curl_error($ch));
        }
        curl_close($ch);
        $data = json_decode((string) $raw, true);
        if ($status < 200 || $status >= 300) {
            throw new \RuntimeException($data['message'] ?? "stash request failed: $status");
        }
        return is_array($data) ? $data : [];
    }

    private static function postJson(string $path, array $payload): array
    {
        return self::request($path, json_encode($payload), ['Content-Type: application/json']);
    }

    /**
     * Upload file (maks 50 MB). $expiry: 5m|1h|1d|1mo|forever.
     * $maxDownloads: 1|3|10|null. Hasil berisi id, url, dl, delete_token
     * (simpan, cuma muncul sekali).
     * Upload a file (max 50 MB). Result has id, url, dl, delete_token
     * (keep it, shown only once).
     */
    public static function upload(string $path, string $expiry = '1d', ?int $maxDownloads = null): array
    {
        $data = file_get_contents($path);
        if ($data === false) {
            throw new \RuntimeException("cannot read file: $path");
        }
        $name = basename($path);
        $mime = mime_content_type($path) ?: 'application/octet-stream';
        $sha = hash('sha256', $data);
        $size = strlen($data);

        if ($size < self::THRESHOLD) {
            $fields = [
                'file' => new \CURLStringFile($data, $name, $mime),
                'expiry' => $expiry,
                'sha' => $sha,
            ];
            if ($maxDownloads !== null) {
                $fields['maxDownloads'] = (string) $maxDownloads;
            }
            return self::request('/api/upload', $fields);
        }

        $uploadId = substr(bin2hex(random_bytes(16)), 0, 22);
        $total = (int) ceil($size / self::CHUNK);
        for ($i = 0; $i < $total; $i++) {
            $fields = [
                'uploadId' => $uploadId,
                'index' => (string) $i,
                'total' => (string) $total,
                'chunk' => new \CURLStringFile(substr($data, $i * self::CHUNK, self::CHUNK), "part-$i", 'application/octet-stream'),
            ];
            if ($i === 0) {
                $fields['sha'] = $sha;
                $fields['expiry'] = $expiry;
                if ($maxDownloads !== null) {
                    $fields['maxDownloads'] = (string) $maxDownloads;
                }
            }
            $res = self::request('/api/upload/chunk', $fields);
            if (!empty($res['dedup'])) {
                return $res;
            }
        }
        return self::postJson('/api/upload/finish', [
            'uploadId' => $uploadId, 'total' => $total, 'name' => $name,
            'mime' => $mime, 'size' => $size, 'sha' => $sha, 'expiry' => $expiry,
            'maxDownloads' => $maxDownloads, 'encrypted' => false,
            'origMime' => null, 'origName' => null,
        ]);
    }

    /** Unduh file, kembalikan bytes / Download a file, returns bytes. */
    public static function download(string $id): string
    {
        $ch = curl_init(self::BASE_URL . '/f/' . rawurlencode($id) . '?raw=1');
        curl_setopt_array($ch, [CURLOPT_RETURNTRANSFER => true, CURLOPT_FOLLOWLOCATION => true, CURLOPT_MAXREDIRS => 5, CURLOPT_TIMEOUT => 180, CURLOPT_USERAGENT => 'stashcc-php/1.0']);
        $raw = curl_exec($ch);
        $status = curl_getinfo($ch, CURLINFO_RESPONSE_CODE);
        curl_close($ch);
        if ($raw === false || $status < 200 || $status >= 300) {
            throw new \RuntimeException("stash download failed: $status");
        }
        return (string) $raw;
    }

    /** Hapus file pakai delete_token / Delete a file with its delete_token. */
    public static function remove(string $id, string $token): array
    {
        return self::postJson('/api/delete', ['id' => $id, 'token' => $token]);
    }

    /** Perpanjang masa berlaku / Extend lifetime (5m|1h|1d|1mo|forever). */
    public static function extend(string $id, string $token, string $expiry): array
    {
        return self::postJson('/api/extend', ['id' => $id, 'token' => $token, 'expiry' => $expiry]);
    }

    /** Gabungkan 2-20 file jadi album / Combine 2-20 files into an album. */
    public static function album(array $ids): array
    {
        return self::postJson('/api/album', ['ids' => array_values($ids)]);
    }

    /** Laporkan file / Report a file (spam|malware|illegal|privacy|other). */
    public static function report(string $id, string $reason, string $note = ''): array
    {
        return self::postJson('/api/report', ['id' => $id, 'reason' => $reason, 'note' => $note]);
    }

    /** Cek status layanan / Check service status. */
    public static function health(): array
    {
        return self::request('/api/health');
    }
}
