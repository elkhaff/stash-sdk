# stashcc for Java

Java client for [stash.cc.cd](https://stash.cc.cd) — free anonymous file sharing with no signup: upload up to 50 MB, get a short link, set expiry (5 minutes to forever) and download limits, group files into albums. Standard library only (`java.net.http`), no dependencies, Java 17+. Indonesian version: [README.id.md](README.id.md).

> **Encryption note:** this client does plain uploads. Client-side password encryption (AES-GCM, password never reaches the server) is available **only in the JavaScript SDK**.

## Install

Published to GitHub Packages (Maven) as `cc.stash:stashcc:1.0.0` — not on Maven Central yet. GitHub Packages requires authentication with a GitHub token that has `read:packages`.

Maven — add the repository and dependency to `pom.xml`, and a `github` server entry with your GitHub username and token to `~/.m2/settings.xml`:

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
            password = System.getenv('GITHUB_TOKEN') // token with read:packages
        }
    }
}

dependencies {
    implementation 'cc.stash:stashcc:1.0.0'
}
```

Or build from source: `git clone https://github.com/elkhaff/stash-sdk.git`, then `cd stash-sdk/java && mvn install` installs the same coordinates into your local Maven repo.

Or simply copy `src/main/java/cc/stash/Stash.java` into your project — it is a single file with no dependencies.

## Quick start

Upload/management methods return the raw JSON response as a `String` (no JSON library needed); `Stash.field(json, name)` reads simple string fields out of it. `download` returns `byte[]`, `health` returns raw JSON, `isHealthy` returns `boolean`.

```java
import cc.stash.Stash;

import java.nio.file.Path;

public class Main {
    public static void main(String[] args) throws Exception {
        String res = Stash.upload(Path.of("photo.jpg"), "1d", 3);
        String id = Stash.field(res, "id");
        String url = Stash.field(res, "url");                 // https://f.stash.cc.cd/<id>
        String token = Stash.field(res, "delete_token");      // keep it, shown only once
        System.out.println(url);

        byte[] data = Stash.download(id);
        System.out.println(data.length + " bytes");

        Stash.extend(id, token, "1mo");
        String album = Stash.album(id, "anotherId");          // 2-20 ids
        System.out.println(Stash.field(album, "url"));
        Stash.report(id, "spam", "note");
        System.out.println(Stash.isHealthy());
        Stash.remove(id, token);
    }
}
```

Expiry: `5m`, `1h`, `1d`, `1mo`, `forever`. Max downloads: `null` (unlimited) or `1`, `3`, `10`. Max file size 50 MB; files of 4 MB and up are uploaded in 2 MB chunks automatically.

## API

| Method | Returns | Description |
| --- | --- | --- |
| `Stash.upload(Path)` | `String` (raw JSON) | Upload with `1d` expiry, no download limit |
| `Stash.upload(Path, expiry)` | `String` (raw JSON) | Upload with a given expiry |
| `Stash.upload(Path, expiry, maxDownloads)` | `String` (raw JSON) | Full form; JSON has `id`, `url`, `dl`, `delete_token` |
| `Stash.download(id)` | `byte[]` | Download file bytes |
| `Stash.remove(id, token)` / `Stash.delete(id, token)` | `String` (raw JSON) | Delete a file with its `delete_token` |
| `Stash.extend(id, token, expiry)` | `String` (raw JSON) | Extend a file lifetime |
| `Stash.album(List<String> ids)` / `Stash.album(String... ids)` | `String` (raw JSON) | Combine 2-20 files into one album link |
| `Stash.report(id, reason)` / `Stash.report(id, reason, note)` | `String` (raw JSON) | Report a file; reason: `spam\|malware\|illegal\|privacy\|other` |
| `Stash.health()` | `String` (raw JSON) | Service status, e.g. `{"ok":true,"checked_at":"..."}` |
| `Stash.isHealthy()` | `boolean` | `true` when the service is healthy |
| `Stash.field(json, name)` | `String` or `null` | Read a simple string field from a response JSON |

All network methods throw `IOException` (server errors as `Stash.StashException`, which carries the HTTP `status()`) and `InterruptedException`. Invalid expiry / max-downloads / album size / report reason throw `IllegalArgumentException` before any request is sent.

## Support

If stash.cc.cd helps you, consider supporting the developer: [donate via Penggemar](https://penggemar.id/elkaff_void/donate).

## License

MIT © 2026 elkhaff. See [LICENSE](../LICENSE).
