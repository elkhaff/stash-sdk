# stashcc untuk C++

Klien C++17 untuk [stash.cc.cd](https://stash.cc.cd) — berbagi file anonim gratis tanpa daftar: upload sampai 50 MB, dapat link pendek, atur masa berlaku (5 menit sampai selamanya) dan batas download, gabungkan file jadi album. Header-only, dengan [libcurl](https://curl.se/libcurl/) sebagai satu-satunya dependency. English: [README.md](README.md).

> Upload biasa saja. Enkripsi password client-side hanya tersedia di [SDK JavaScript](../javascript/) — klien ini tidak mengenkripsi.

## Install

Belum ada di vcpkg atau Conan — build dari source. Kamu butuh paket development libcurl (`libcurl4-openssl-dev` di Debian/Ubuntu, `curl` via Homebrew di macOS, atau `curl` dari vcpkg di Windows).

Dengan CMake FetchContent (CMake 3.18+):

```cmake
include(FetchContent)
FetchContent_Declare(stashcc
  GIT_REPOSITORY https://github.com/elkhaff/stash-sdk.git
  GIT_TAG main
  SOURCE_SUBDIR cpp)
FetchContent_MakeAvailable(stashcc)

target_link_libraries(your_app PRIVATE stashcc::stashcc)
```

Atau salin [`include/stashcc/stash.hpp`](include/stashcc/stash.hpp) ke proyekmu dan link libcurl sendiri (`-lcurl`).

## Mulai cepat

```cpp
#include <fstream>
#include <iostream>
#include <stashcc/stash.hpp>

int main() {
  try {
    // Mengembalikan body JSON mentah: {"id":...,"url":...,"dl":...,"delete_token":...}
    // Parse pakai library JSON pilihanmu.
    std::string res = stashcc::upload("photo.jpg", "1d", 3);
    std::cout << res << "\n";  // simpan delete_token, hanya muncul sekali

    std::string id = "...";     // dari JSON di atas
    std::string token = "...";  // delete_token dari JSON di atas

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

Semua fungsi ada di namespace `stashcc`, mengembalikan respons JSON mentah sebagai `std::string` (`download` mengembalikan bytes file mentah), melempar `stashcc::Error` bila HTTP/transport gagal (`.status()` berisi kode HTTP, `0` untuk error transport) dan `std::invalid_argument` bila argumen salah.

| Fungsi | Deskripsi |
| --- | --- |
| `upload(path, expiry = "1d", max_downloads = 0)` | Upload file dari disk. Mengembalikan JSON berisi `id`, `url`, `dl`, `delete_token`. |
| `upload_bytes(name, data, expiry = "1d", max_downloads = 0)` | Upload bytes dari memori dengan nama file tertentu. |
| `download(id)` | Unduh file, mengembalikan bytes mentah. |
| `remove(id, token)` | Hapus file pakai `delete_token`-nya. |
| `extend(id, token, expiry)` | Perpanjang masa berlaku file. |
| `album(ids)` | Gabungkan 2–20 id file jadi satu link album. |
| `report(id, reason, note = "")` | Laporkan file: `spam`, `malware`, `illegal`, `privacy`, `other`. |
| `health()` | Status layanan: `{"ok": bool, "checked_at": string}`. |

Masa berlaku: `5m`, `1h`, `1d`, `1mo`, `forever`. Batas download: `0` = tanpa batas, atau `1`, `3`, `10`. Ukuran file maks 50 MB; file 4 MB ke atas otomatis diupload per chunk 2 MB (dengan dedup SHA-256 di server).

Dokumentasi API lengkap: https://stash.cc.cd/docs

## Dukungan

Kalau stash.cc.cd membantumu, pertimbangkan mendukung developer-nya: [donasi via Penggemar](https://penggemar.id/elkaff_void/donate).

## Lisensi

MIT © 2026 elkhaff. Lihat [LICENSE](../LICENSE).
