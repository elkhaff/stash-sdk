# stashcc for Kotlin

Kotlin client for [stash.cc.cd](https://stash.cc.cd) — free anonymous file sharing with no signup: upload up to 50 MB, get a short link, set expiry (5 minutes to forever) and download limits, group files into albums. Built on `java.net.http`, no external dependencies, Kotlin/JVM on JDK 17+. Indonesian version: [README.id.md](README.id.md).

> **Encryption note:** this client does plain uploads. Client-side password encryption (AES-GCM, password never reaches the server) is available **only in the JavaScript SDK**.

## Install

Published to GitHub Packages (Maven) as `cc.stash:stashcc-kotlin:1.0.0` — not on Maven Central yet. GitHub Packages requires authentication with a GitHub token that has `read:packages`.

Gradle (Kotlin DSL):

```kotlin
repositories {
    maven {
        url = uri("https://maven.pkg.github.com/elkhaff/stash-sdk")
        credentials {
            username = System.getenv("GITHUB_ACTOR")
            password = System.getenv("GITHUB_TOKEN") // token with read:packages
        }
    }
}

dependencies {
    implementation("cc.stash:stashcc-kotlin:1.0.0")
}
```

Maven users add the same repository (`https://maven.pkg.github.com/elkhaff/stash-sdk`, server id `github` in `~/.m2/settings.xml`) and depend on `cc.stash:stashcc-kotlin:1.0.0`.

Or simply copy `src/main/kotlin/cc/stash/Stash.kt` into your project — it is a single file with no external dependencies.

## Quick start

Upload/management functions return the raw JSON response as a `String` (no JSON library needed); `Stash.field(json, name)` reads simple string fields out of it. `download` returns `ByteArray`, `health` returns raw JSON, `isHealthy` returns `Boolean`.

```kotlin
import cc.stash.Stash
import java.nio.file.Path

fun main() {
    val res = Stash.upload(Path.of("photo.jpg"), expiry = "1d", maxDownloads = 3)
    val id = Stash.field(res, "id")!!
    val url = Stash.field(res, "url")                 // https://f.stash.cc.cd/<id>
    val token = Stash.field(res, "delete_token")!!    // keep it, shown only once
    println(url)

    val data = Stash.download(id)
    println("${data.size} bytes")

    Stash.extend(id, token, "1mo")
    val album = Stash.album(id, "anotherId")          // 2-20 ids
    println(Stash.field(album, "url"))
    Stash.report(id, "spam", "note")
    println(Stash.isHealthy())
    Stash.remove(id, token)
}
```

Expiry: `5m`, `1h`, `1d`, `1mo`, `forever`. Max downloads: `null` (unlimited) or `1`, `3`, `10`. Max file size 50 MB; files of 4 MB and up are uploaded in 2 MB chunks automatically.

## API

| Function | Returns | Description |
| --- | --- | --- |
| `Stash.upload(path, expiry = "1d", maxDownloads = null)` | `String` (raw JSON) | Upload a file; JSON has `id`, `url`, `dl`, `delete_token` |
| `Stash.download(id)` | `ByteArray` | Download file bytes |
| `Stash.remove(id, token)` / `Stash.delete(id, token)` | `String` (raw JSON) | Delete a file with its `delete_token` |
| `Stash.extend(id, token, expiry)` | `String` (raw JSON) | Extend a file lifetime |
| `Stash.album(ids: List<String>)` / `Stash.album(vararg ids)` | `String` (raw JSON) | Combine 2-20 files into one album link |
| `Stash.report(id, reason, note = "")` | `String` (raw JSON) | Report a file; reason: `spam\|malware\|illegal\|privacy\|other` |
| `Stash.health()` | `String` (raw JSON) | Service status, e.g. `{"ok":true,"checked_at":"..."}` |
| `Stash.isHealthy()` | `Boolean` | `true` when the service is healthy |
| `Stash.field(json, name)` | `String?` | Read a simple string field from a response JSON |

Server errors throw `cc.stash.StashException` (an `IOException` carrying the HTTP `status`). Invalid expiry / max-downloads / album size / report reason throw `IllegalArgumentException` before any request is sent.

## Support

If stash.cc.cd helps you, consider supporting the developer: [donate via Penggemar](https://penggemar.id/elkaff_void/donate).

## License

MIT © 2026 elkhaff. See [LICENSE](../LICENSE).
