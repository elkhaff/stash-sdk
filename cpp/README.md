# stashcc for C++

C++17 client for [stash.cc.cd](https://stash.cc.cd) — free anonymous file sharing with no signup: upload up to 50 MB, get a short link, set expiry (5 minutes to forever) and download limits, group files into albums. Header-only, with [libcurl](https://curl.se/libcurl/) as the only dependency. Indonesian: [README.id.md](README.id.md).

> Plain uploads only. Client-side password encryption is available in the [JavaScript SDK](../javascript/) only — this client does not encrypt.

## Install

Not on vcpkg or Conan (yet) — build from source. You need the libcurl development package (`libcurl4-openssl-dev` on Debian/Ubuntu, `curl` via Homebrew on macOS, or vcpkg's `curl` on Windows).

With CMake FetchContent (CMake 3.18+):

```cmake
include(FetchContent)
FetchContent_Declare(stashcc
  GIT_REPOSITORY https://github.com/elkhaff/stash-sdk.git
  GIT_TAG main
  SOURCE_SUBDIR cpp)
FetchContent_MakeAvailable(stashcc)

target_link_libraries(your_app PRIVATE stashcc::stashcc)
```

Or copy [`include/stashcc/stash.hpp`](include/stashcc/stash.hpp) into your project and link libcurl yourself (`-lcurl`).

## Quick start

```cpp
#include <fstream>
#include <iostream>
#include <stashcc/stash.hpp>

int main() {
  try {
    // Returns the raw JSON body: {"id":...,"url":...,"dl":...,"delete_token":...}
    // Parse it with your JSON library of choice.
    std::string res = stashcc::upload("photo.jpg", "1d", 3);
    std::cout << res << "\n";  // keep delete_token, shown only once

    std::string id = "...";     // from the JSON above
    std::string token = "...";  // delete_token from the JSON above

    std::string bytes = stashcc::download(id);
    std::ofstream("copy.jpg", std::ios::binary) << bytes;

    std::cout << stashcc::extend(id, token, "1mo") << "\n";
    std::cout << stashcc::album({id, "another-id"}) << "\n";
    std::cout << stashcc::report(id, "spam", "note") << "\n";
    std::cout << stashcc::health() << "\n";  // {"ok":true,"checked_at":"..."}
    std::cout << stashcc::remove(id, token) << "\n";
  } catch (const stashcc::Error& e) {
    std::cerr << "stash error (" << e.status() << "): " << e.what() << "\n";
    return 1;
  }
}
```

## API

All functions live in namespace `stashcc`, return the raw JSON response as `std::string` (`download` returns the raw file bytes), throw `stashcc::Error` on HTTP/transport failure (`.status()` holds the HTTP code, `0` for transport errors) and `std::invalid_argument` on bad arguments.

| Function | Description |
| --- | --- |
| `upload(path, expiry = "1d", max_downloads = 0)` | Upload a file from disk. Returns JSON with `id`, `url`, `dl`, `delete_token`. |
| `upload_bytes(name, data, expiry = "1d", max_downloads = 0)` | Upload in-memory bytes under a file name. |
| `download(id)` | Download a file, returns raw bytes. |
| `remove(id, token)` | Delete a file with its `delete_token`. |
| `extend(id, token, expiry)` | Extend a file's lifetime. |
| `album(ids)` | Combine 2–20 file ids into one album link. |
| `report(id, reason, note = "")` | Report a file: `spam`, `malware`, `illegal`, `privacy`, `other`. |
| `health()` | Service status: `{"ok": bool, "checked_at": string}`. |

Expiry: `5m`, `1h`, `1d`, `1mo`, `forever`. Max downloads: `0` = unlimited, or `1`, `3`, `10`. Max file size 50 MB; files of 4 MB and up are uploaded automatically in 2 MB chunks (with server-side dedup by SHA-256).

Full API docs: https://stash.cc.cd/docs

## Support

If stash.cc.cd helps you, consider supporting the developer: [donate via Penggemar](https://penggemar.id/elkaff_void/donate).

## License

MIT © 2026 elkhaff. See [LICENSE](../LICENSE).
