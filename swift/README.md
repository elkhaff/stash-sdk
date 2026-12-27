# stashcc for Swift

Swift client for [stash.cc.cd](https://stash.cc.cd) — free anonymous file sharing with no signup: upload up to 50 MB, get a short link, set expiry (5 minutes to forever) and download limits, group files into albums. No dependencies (Foundation `URLSession` + CryptoKit SHA-256), `async`/`await` API for macOS 12+ / iOS 15+. Indonesian version: [README.id.md](README.id.md).

> Plain uploads only. Client-side password encryption (AES-GCM, password never reaches the server) is available in the [JavaScript SDK](../javascript/) only — this Swift client does not encrypt.

## Install

Add this repository as a Swift Package Manager dependency (Xcode: File → Add Package Dependencies, or in your `Package.swift`):

```swift
dependencies: [
    .package(url: "https://github.com/elkhaff/stash-sdk.git", branch: "main")
]
```

then add the `Stashcc` library to your target. From a local checkout you can point at this folder instead:

```swift
dependencies: [
    .package(path: "../stash-sdk/swift")
]
```

Requires macOS 12+ / iOS 15+ (CryptoKit is Apple-platforms only, so this package does not build on Linux).

## Quick start

```swift
import Foundation
import Stashcc

let fileURL = URL(fileURLWithPath: "photo.jpg")
let res = try await Stash.upload(fileURL: fileURL, expiry: "1d", maxDownloads: 3)
print(res["url"] as? String ?? "")           // https://f.stash.cc.cd/<id>
print(res["delete_token"] as? String ?? "")  // keep it, shown only once

let id = res["id"] as? String ?? ""
let token = res["delete_token"] as? String ?? ""
let data = try await Stash.download(id: id)
_ = try await Stash.extend(id: id, token: token, expiry: "1mo")
_ = try await Stash.remove(id: id, token: token)
let album = try await Stash.album(ids: ["<id1>", "<id2>"])
_ = try await Stash.report(id: id, reason: "spam", note: "note")
print(try await Stash.health()) // ["ok": true, "checked_at": ...]
```

Files >= 4 MB are uploaded automatically in 2 MB chunks. Expiry: `5m`, `1h`, `1d`, `1mo`, `forever`. Max downloads: `1`, `3`, `10` (omit for unlimited). Max file size 50 MB.

## API

All calls are static methods on `Stash`, are `async throws`, return the decoded JSON object as `[String: Any]` unless noted, and throw `StashError` on a server error.

| Method | Description |
| --- | --- |
| `Stash.upload(fileURL:expiry:maxDownloads:)` | Upload a file. Returns `id`, `url`, `dl`, `delete_token` (shown only once). |
| `Stash.upload(data:name:mime:expiry:maxDownloads:)` | Same as above, from raw `Data`. |
| `Stash.download(id:)` | Download a file; returns `Data`. |
| `Stash.download(id:to:)` | Download a file and write it to a destination URL. |
| `Stash.remove(id:token:)` | Delete a file using its `delete_token`. |
| `Stash.extend(id:token:expiry:)` | Extend a file's lifetime (`5m`/`1h`/`1d`/`1mo`/`forever`). |
| `Stash.album(ids:)` | Combine 2-20 file ids into one album link. |
| `Stash.report(id:reason:note:)` | Report a file; reason: `spam`, `malware`, `illegal`, `privacy`, `other`. |
| `Stash.health()` | Service status: `["ok": Bool, "checked_at": String]`. |

Full API docs: https://stash.cc.cd/docs

## Support

If stash.cc.cd helps you, consider supporting the developer: [donate via Penggemar](https://penggemar.id/elkaff_void/donate).

## License

MIT © 2026 elkhaff. See [LICENSE](../LICENSE).
