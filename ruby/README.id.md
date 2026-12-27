# stashcc untuk Ruby

Client Ruby untuk [stash.cc.cd](https://stash.cc.cd) — berbagi file anonim gratis tanpa daftar: upload hingga 50 MB, dapat tautan pendek, atur masa berlaku (5 menit sampai selamanya) dan batas unduhan, gabungkan file jadi album. Stdlib saja (`net/http`), tanpa gem tambahan. English: [README.md](README.md).

## Instalasi

Dari [RubyGems.org](https://rubygems.org/gems/stashcc):

```bash
gem install stashcc
```

Atau di Gemfile: `gem "stashcc", "~> 1.0"`.

Juga terbit di GitHub Packages sebagai gem `stashcc`. GitHub Packages butuh autentikasi token GitHub dengan `read:packages`:

```bash
bundle config set --global https://rubygems.pkg.github.com/elkhaff USERNAME:TOKEN
```

```ruby
# Gemfile
source "https://rubygems.pkg.github.com/elkhaff" do
  gem "stashcc", "1.0.0"
end
```

Atau pakai dari source: clone repository-nya lalu arahkan Bundler ke folder lokalnya (`gem "stashcc", path: "path/to/stash-sdk/ruby"`), atau build lalu install gem-nya secara lokal (`cd stash-sdk/ruby && gem build stashcc.gemspec && gem install ./stashcc-1.0.0.gem`).

## Mulai cepat

```ruby
require "stashcc"

res = Stashcc.upload("foto.jpg", expiry: "1d", max_downloads: 3)
puts res["url"]           # https://f.stash.cc.cd/<id>
puts res["delete_token"]  # simpan, cuma muncul sekali

data = Stashcc.download(res["id"]) # atau Stashcc.download(res["id"], dest: "foto.jpg") sekalian disimpan
Stashcc.extend(res["id"], res["delete_token"], "1mo")
Stashcc.remove(res["id"], res["delete_token"])
album = Stashcc.album([id1, id2])
Stashcc.report(res["id"], "spam", "catatan")
puts Stashcc.health       # {"ok"=>true, "checked_at"=>"..."}
```

Error dari server melempar `Stashcc::Error` (dengan `status` bila ada).

## API

Semua method ada di module `Stashcc`. Respons JSON dikembalikan sebagai `Hash` (dari `JSON.parse`), persis seperti yang dikirim server.

| Method | Deskripsi | Hasil |
| --- | --- | --- |
| `Stashcc.upload(path, expiry: "1d", max_downloads: nil)` | Upload file (maks 50 MB; otomatis chunked mulai 4 MB). | Hash berisi `"id"`, `"url"`, `"dl"`, `"delete_token"` |
| `Stashcc.download(id, dest: nil)` | Unduh file; sekalian ditulis ke `dest` bila diisi. | String (bytes) |
| `Stashcc.remove(id, token)` | Hapus file pakai `delete_token`-nya. | Hash |
| `Stashcc.extend(id, token, expiry)` | Perpanjang masa berlaku file. | Hash |
| `Stashcc.album(ids)` | Gabungkan 2–20 file jadi satu tautan album. | Hash |
| `Stashcc.report(id, reason, note = "")` | Laporkan file. Alasan: `"spam"`, `"malware"`, `"illegal"`, `"privacy"`, `"other"`. | Hash |
| `Stashcc.health` | Cek status layanan. | Hash berisi `"ok"`, `"checked_at"` |

Masa berlaku: `"5m"`, `"1h"`, `"1d"`, `"1mo"`, `"forever"`. Batas unduhan: `1`, `3`, `10`, atau `nil` untuk tanpa batas. Ukuran file maksimal 50 MB.

## Catatan enkripsi

Client ini hanya upload biasa. Enkripsi password client-side (AES-GCM, password tidak pernah sampai ke server) hanya tersedia di SDK JavaScript — file yang diupload dari Ruby tidak terenkripsi.

## Dukung

Kalau stash.cc.cd membantumu, pertimbangkan mendukung pengembangnya: [donasi via Penggemar](https://penggemar.id/elkaff_void/donate).

## Lisensi

MIT © 2026 elkhaff. Lihat [LICENSE](../LICENSE).
