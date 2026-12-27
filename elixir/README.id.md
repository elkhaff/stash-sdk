# stashcc untuk Elixir

Klien Elixir untuk [stash.cc.cd](https://stash.cc.cd) — berbagi file anonim gratis tanpa daftar: upload sampai 50 MB, dapat link pendek, atur masa berlaku (5 menit sampai selamanya) dan batas download, gabungkan file jadi album. Tanpa dependency Hex: HTTP memakai `:httpc` (inets/ssl bawaan OTP), hashing memakai `:crypto`, JSON memakai modul `:json` bawaan OTP 27. English: [README.md](README.md).

> Upload biasa saja. Enkripsi password client-side hanya tersedia di [SDK JavaScript](../javascript/) — klien ini tidak mengenkripsi.

## Install

Dari [Hex.pm](https://hex.pm/packages/stashcc), tambahkan ke `mix.exs`:

```elixir
defp deps do
  [
    {:stashcc, "~> 1.0"}
  ]
end
```

Atau pakai sebagai git dependency:

```elixir
{:stashcc, git: "https://github.com/elkhaff/stash-sdk.git", sparse: "elixir"}
```

Butuh Elixir `~> 1.17`. OTP 27 disarankan: di OTP lebih lama request tetap jalan (encoder JSON kecil bawaan dipakai), tetapi respons dikembalikan sebagai string JSON mentah, bukan map hasil decode.

## Mulai cepat

```elixir
{:ok, res} = Stashcc.upload("photo.jpg", expiry: "1d", max_downloads: 3)
IO.puts(res["url"])           # https://f.stash.cc.cd/<id>
IO.puts(res["delete_token"])  # simpan, hanya muncul sekali

{:ok, bytes} = Stashcc.download(res["id"])
File.write!("copy.jpg", bytes)

{:ok, _} = Stashcc.extend(res["id"], res["delete_token"], "1mo")
{:ok, album} = Stashcc.album([res["id"], other_id])
{:ok, _} = Stashcc.report(res["id"], "spam", "note")
{:ok, health} = Stashcc.health()  # %{"ok" => true, "checked_at" => "..."}
{:ok, _} = Stashcc.remove(res["id"], res["delete_token"])
```

## API

Semua fungsi ada di module `Stashcc` dan mengembalikan `{:ok, hasil}` atau `{:error, alasan}`. Kegagalan HTTP mengembalikan `{:error, {:http, status, body}}`; argumen tidak valid mengembalikan atom seperti `{:error, :invalid_expiry}`.

| Fungsi | Deskripsi |
| --- | --- |
| `upload(path, opts \\ [])` | Upload file. Opsi `:expiry`, `:max_downloads`. Mengembalikan `%{"id" => _, "url" => _, "dl" => _, "delete_token" => _}`. |
| `download(id)` | Unduh file, mengembalikan `{:ok, bytes}`. |
| `remove(id, token)` | Hapus file pakai `delete_token`-nya. |
| `extend(id, token, expiry)` | Perpanjang masa berlaku file. |
| `album(ids)` | Gabungkan 2–20 id file jadi satu link album. |
| `report(id, reason, note \\ "")` | Laporkan file: `"spam"`, `"malware"`, `"illegal"`, `"privacy"`, `"other"`. |
| `health()` | Status layanan: `%{"ok" => boolean, "checked_at" => string}`. |

Masa berlaku: `"5m"`, `"1h"`, `"1d"`, `"1mo"`, `"forever"` (default `"1d"`). Batas download: `1`, `3`, `10`, atau kosongkan untuk tanpa batas. Ukuran file maks 50 MB; file 4 MB ke atas otomatis diupload per chunk 2 MB (dengan dedup SHA-256 di server).

Dokumentasi API lengkap: https://stash.cc.cd/docs

## Dukungan

Kalau stash.cc.cd membantumu, pertimbangkan mendukung developer-nya: [donasi via Penggemar](https://penggemar.id/elkaff_void/donate).

## Lisensi

MIT © 2026 elkhaff. Lihat [LICENSE](../LICENSE).
