# stashcc untuk Java

Client Java untuk [stash.cc.cd](https://stash.cc.cd) — berbagi file anonim gratis tanpa daftar: upload sampai 50 MB, dapat tautan pendek, atur masa berlaku (5 menit sampai selamanya) dan batas unduhan, gabungkan file jadi album. Stdlib saja (`java.net.http`), tanpa dependency, Java 17+. Versi Inggris: [README.md](README.md).

> **Catatan enkripsi:** client ini upload biasa. Enkripsi client-side dengan password (AES-GCM, password tidak pernah sampai ke server) hanya tersedia di **SDK JavaScript**.

## Install

Terbit di GitHub Packages (Maven) sebagai `cc.stash:stashcc:1.0.0` — belum ada di Maven Central. GitHub Packages butuh autentikasi token GitHub dengan `read:packages`.

Maven — tambahkan repository dan dependency ke `pom.xml`, dan entri server `github` berisi username GitHub dan tokenmu ke `~/.m2/settings.xml`:

```xml
<repositories>
    <repository>
        <id>github</id>
        <url>https://maven.pkg.github.com/elkhaff/stash-sdk</url>
    </repository>
</repositories>

<dependency>
    <groupId>cc.stash</groupId>
    <artifactId>stashcc</artifactId>
    <version>1.0.0</version>
</dependency>
```

Gradle:

```groovy
repositories {
    maven {
        url = uri('https://maven.pkg.github.com/elkhaff/stash-sdk')
        credentials {
            username = System.getenv('GITHUB_ACTOR')
            password = System.getenv('GITHUB_TOKEN') // token dengan read:packages
        }
    }
}

dependencies {
    implementation 'cc.stash:stashcc:1.0.0'
}
```

Atau build dari source: `git clone https://github.com/elkhaff/stash-sdk.git`, lalu `cd stash-sdk/java && mvn install` memasang koordinat yang sama ke repo Maven lokalmu.

Atau salin saja `src/main/java/cc/stash/Stash.java` ke proyekmu — satu file, tanpa dependency.

## Mulai cepat

Metode upload/manajemen mengembalikan JSON mentah sebagai `String` (tanpa library JSON); `Stash.field(json, name)` membaca field string sederhana dari JSON itu. `download` mengembalikan `byte[]`, `health` JSON mentah, `isHealthy` `boolean`.

```java
import cc.stash.Stash;

import java.nio.file.Path;

public class Main {
    public static void main(String[] args) throws Exception {
        String res = Stash.upload(Path.of("photo.jpg"), "1d", 3);
        String id = Stash.field(res, "id");
        String url = Stash.field(res, "url");                 // https://f.stash.cc.cd/<id>
        String token = Stash.field(res, "delete_token");      // simpan, cuma muncul sekali
        System.out.println(url);

        byte[] data = Stash.download(id);
        System.out.println(data.length + " bytes");

        Stash.extend(id, token, "1mo");
        String album = Stash.album(id, "anotherId");          // 2-20 id
        System.out.println(Stash.field(album, "url"));
        Stash.report(id, "spam", "note");
        System.out.println(Stash.isHealthy());
        Stash.remove(id, token);
    }
}
```

Masa berlaku: `5m`, `1h`, `1d`, `1mo`, `forever`. Batas unduhan: `null` (tanpa batas) atau `1`, `3`, `10`. Maksimal 50 MB; file 4 MB ke atas diunggah per potongan 2 MB otomatis.

## API

| Metode | Mengembalikan | Keterangan |
| --- | --- | --- |
| `Stash.upload(Path)` | `String` (JSON mentah) | Upload expiry `1d`, tanpa batas unduhan |
| `Stash.upload(Path, expiry)` | `String` (JSON mentah) | Upload dengan expiry tertentu |
| `Stash.upload(Path, expiry, maxDownloads)` | `String` (JSON mentah) | Bentuk lengkap; JSON berisi `id`, `url`, `dl`, `delete_token` |
| `Stash.download(id)` | `byte[]` | Unduh bytes file |
| `Stash.remove(id, token)` / `Stash.delete(id, token)` | `String` (JSON mentah) | Hapus file pakai `delete_token` |
| `Stash.extend(id, token, expiry)` | `String` (JSON mentah) | Perpanjang masa berlaku file |
| `Stash.album(List<String> ids)` / `Stash.album(String... ids)` | `String` (JSON mentah) | Gabungkan 2-20 file jadi satu tautan album |
| `Stash.report(id, reason)` / `Stash.report(id, reason, note)` | `String` (JSON mentah) | Laporkan file; reason: `spam\|malware\|illegal\|privacy\|other` |
| `Stash.health()` | `String` (JSON mentah) | Status layanan, mis. `{"ok":true,"checked_at":"..."}` |
| `Stash.isHealthy()` | `boolean` | `true` bila layanan sehat |
| `Stash.field(json, name)` | `String` atau `null` | Baca field string sederhana dari JSON respons |

Semua metode jaringan melempar `IOException` (error server sebagai `Stash.StashException` yang membawa `status()` HTTP) dan `InterruptedException`. Expiry / batas unduhan / ukuran album / reason laporan yang tidak valid melempar `IllegalArgumentException` sebelum request dikirim.

## Dukungan

Kalau stash.cc.cd membantumu, pertimbangkan mendukung pengembangnya: [donasi lewat Penggemar](https://penggemar.id/elkaff_void/donate).

## Lisensi

MIT © 2026 elkhaff. Lihat [LICENSE](../LICENSE).
