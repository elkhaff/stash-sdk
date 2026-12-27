# stashcc untuk Kotlin

Client Kotlin untuk [stash.cc.cd](https://stash.cc.cd) — berbagi file anonim gratis tanpa daftar: upload sampai 50 MB, dapat tautan pendek, atur masa berlaku (5 menit sampai selamanya) dan batas unduhan, gabungkan file jadi album. Berbasis `java.net.http`, tanpa dependency eksternal, Kotlin/JVM di JDK 17+. Versi Inggris: [README.md](README.md).

> **Catatan enkripsi:** client ini upload biasa. Enkripsi client-side dengan password (AES-GCM, password tidak pernah sampai ke server) hanya tersedia di **SDK JavaScript**.

## Install

Terbit di GitHub Packages (Maven) sebagai `cc.stash:stashcc-kotlin:1.0.0` — belum ada di Maven Central. GitHub Packages butuh autentikasi token GitHub dengan `read:packages`.

Gradle (Kotlin DSL):

```kotlin
repositories {
    maven {
        url = uri("https://maven.pkg.github.com/elkhaff/stash-sdk")
        credentials {
            username = System.getenv("GITHUB_ACTOR")
            password = System.getenv("GITHUB_TOKEN") // token dengan read:packages
        }
    }
}

dependencies {
    implementation("cc.stash:stashcc-kotlin:1.0.0")
}
```

Pengguna Maven tambahkan repository yang sama (`https://maven.pkg.github.com/elkhaff/stash-sdk`, server id `github` di `~/.m2/settings.xml`) dan pakai `cc.stash:stashcc-kotlin:1.0.0`.

Atau salin saja `src/main/kotlin/cc/stash/Stash.kt` ke proyekmu — satu file, tanpa dependency eksternal.

## Mulai cepat

Fungsi upload/manajemen mengembalikan JSON mentah sebagai `String` (tanpa library JSON); `Stash.field(json, name)` membaca field string sederhana dari JSON itu. `download` mengembalikan `ByteArray`, `health` JSON mentah, `isHealthy` `Boolean`.

```kotlin
import cc.stash.Stash
import java.nio.file.Path

fun main() {
    val res = Stash.upload(Path.of("photo.jpg"), expiry = "1d", maxDownloads = 3)
    val id = Stash.field(res, "id")!!
    val url = Stash.field(res, "url")                 // https://f.stash.cc.cd/<id>
    val token = Stash.field(res, "delete_token")!!    // simpan, cuma muncul sekali
    println(url)

    val data = Stash.download(id)
    println("${data.size} bytes")

    Stash.extend(id, token, "1mo")
    val album = Stash.album(id, "anotherId")          // 2-20 id
    println(Stash.field(album, "url"))
    Stash.report(id, "spam", "note")
    println(Stash.isHealthy())
    Stash.remove(id, token)
}
```

Masa berlaku: `5m`, `1h`, `1d`, `1mo`, `forever`. Batas unduhan: `null` (tanpa batas) atau `1`, `3`, `10`. Maksimal 50 MB; file 4 MB ke atas diunggah per potongan 2 MB otomatis.

## API

| Fungsi | Mengembalikan | Keterangan |
| --- | --- | --- |
| `Stash.upload(path, expiry = "1d", maxDownloads = null)` | `String` (JSON mentah) | Upload file; JSON berisi `id`, `url`, `dl`, `delete_token` |
| `Stash.download(id)` | `ByteArray` | Unduh bytes file |
| `Stash.remove(id, token)` / `Stash.delete(id, token)` | `String` (JSON mentah) | Hapus file pakai `delete_token` |
| `Stash.extend(id, token, expiry)` | `String` (JSON mentah) | Perpanjang masa berlaku file |
| `Stash.album(ids: List<String>)` / `Stash.album(vararg ids)` | `String` (JSON mentah) | Gabungkan 2-20 file jadi satu tautan album |
| `Stash.report(id, reason, note = "")` | `String` (JSON mentah) | Laporkan file; reason: `spam\|malware\|illegal\|privacy\|other` |
| `Stash.health()` | `String` (JSON mentah) | Status layanan, mis. `{"ok":true,"checked_at":"..."}` |
| `Stash.isHealthy()` | `Boolean` | `true` bila layanan sehat |
| `Stash.field(json, name)` | `String?` | Baca field string sederhana dari JSON respons |

Error server melempar `cc.stash.StashException` (`IOException` yang membawa `status` HTTP). Expiry / batas unduhan / ukuran album / reason laporan yang tidak valid melempar `IllegalArgumentException` sebelum request dikirim.

## Dukungan

Kalau stash.cc.cd membantumu, pertimbangkan mendukung pengembangnya: [donasi lewat Penggemar](https://penggemar.id/elkaff_void/donate).

## Lisensi

MIT © 2026 elkhaff. Lihat [LICENSE](../LICENSE).
