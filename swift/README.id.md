# stashcc untuk Swift

Client Swift untuk [stash.cc.cd](https://stash.cc.cd) — berbagi file anonim gratis tanpa daftar: upload sampai 50 MB, dapat link pendek, atur masa berlaku (5 menit sampai selamanya) dan batas unduhan, gabungkan file jadi album. Tanpa dependency (Foundation `URLSession` + SHA-256 CryptoKit), API `async`/`await` untuk macOS 12+ / iOS 15+. Versi Inggris: [README.md](README.md).

> Upload biasa saja. Enkripsi password client-side (AES-GCM, password tidak pernah sampai ke server) hanya tersedia di [SDK JavaScript](../javascript/) — client Swift ini tidak mengenkripsi.

## Install

Tambahkan repo ini sebagai dependency Swift Package Manager (Xcode: File → Add Package Dependencies, atau di `Package.swift` kamu):

```swift
dependencies: [
    .package(url: "https://github.com/elkhaff/stash-sdk.git", branch: "main")
]
```

lalu tambahkan library `Stashcc` ke target kamu. Dari checkout lokal, bisa arahkan ke folder ini:

```swift
dependencies: [
    .package(path: "../stash-sdk/swift")
]
```

Butuh macOS 12+ / iOS 15+ (CryptoKit hanya ada di platform Apple, jadi package ini tidak bisa di-build di Linux).

## Mulai cepat

```swift
import Foundation
import Stashcc

let fileURL = URL(fileURLWithPath: "photo.jpg")
let res = try await Stash.upload(fileURL: fileURL, expiry: "1d", maxDownloads: 3)
print(res["url"] as? String ?? "")           // https://f.stash.cc.cd/<id>
print(res["delete_token"] as? String ?? "")  // simpan, cuma muncul sekali

let id = res["id"] as? String ?? ""
let token = res["delete_token"] as? String ?? ""
let data = try await Stash.download(id: id)
_ = try await Stash.extend(id: id, token: token, expiry: "1mo")
_ = try await Stash.remove(id: id, token: token)
let album = try await Stash.album(ids: ["<id1>", "<id2>"])
_ = try await Stash.report(id: id, reason: "spam", note: "catatan")
print(try await Stash.health()) // ["ok": true, "checked_at": ...]
```

File >= 4 MB otomatis diupload per potongan 2 MB. Masa berlaku: `5m`, `1h`, `1d`, `1mo`, `forever`. Maks unduhan: `1`, `3`, `10` (kosongkan untuk tanpa batas). Ukuran file maks 50 MB.

## API

Semua panggilan adalah method static di `Stash`, bersifat `async throws`, mengembalikan objek JSON ter-decode sebagai `[String: Any]` kecuali disebutkan lain, dan melempar `StashError` saat server mengembalikan error.

| Method | Deskripsi |
| --- | --- |
| `Stash.upload(fileURL:expiry:maxDownloads:)` | Upload file. Mengembalikan `id`, `url`, `dl`, `delete_token` (cuma muncul sekali). |
| `Stash.upload(data:name:mime:expiry:maxDownloads:)` | Sama seperti di atas, dari `Data` mentah. |
| `Stash.download(id:)` | Unduh file; mengembalikan `Data`. |
| `Stash.download(id:to:)` | Unduh file dan tulis ke URL tujuan. |
| `Stash.remove(id:token:)` | Hapus file pakai `delete_token`-nya. |
| `Stash.extend(id:token:expiry:)` | Perpanjang masa berlaku file (`5m`/`1h`/`1d`/`1mo`/`forever`). |
| `Stash.album(ids:)` | Gabungkan 2-20 id file jadi satu link album. |
| `Stash.report(id:reason:note:)` | Laporkan file; reason: `spam`, `malware`, `illegal`, `privacy`, `other`. |
| `Stash.health()` | Status layanan: `["ok": Bool, "checked_at": String]`. |

Dokumentasi API lengkap: https://stash.cc.cd/docs

## Dukungan

Kalau stash.cc.cd membantu kamu, pertimbangkan mendukung pengembangnya: [donasi via Penggemar](https://penggemar.id/elkaff_void/donate).

## Lisensi

MIT © 2026 elkhaff. Lihat [LICENSE](../LICENSE).
