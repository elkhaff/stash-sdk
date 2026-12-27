# stashcc untuk Rust

[English](README.md) · **Bahasa Indonesia**

Client Rust untuk [stash.cc.cd](https://stash.cc.cd) (ureq + serde_json). Upload biasa; enkripsi password client-side hanya di SDK JavaScript.

Terbit di [crates.io](https://crates.io/crates/stashcc):

```bash
cargo add stashcc
```

Atau di `Cargo.toml`: `stashcc = "1.0.0"`.

```rust
use std::path::Path;

fn main() -> stashcc::Result<()> {
    let res = stashcc::upload(Path::new("foto.jpg"), "1d", Some(3))?;
    println!("{}", res["url"]);          // https://f.stash.cc.cd/<id>
    println!("{}", res["delete_token"]); // simpan, cuma muncul sekali

    let id = res["id"].as_str().unwrap();
    let token = res["delete_token"].as_str().unwrap();
    let data = stashcc::download(id)?;
    let _ = data;
    stashcc::extend(id, token, "1mo")?;
    stashcc::remove(id, token)?;
    let album = stashcc::album(&[id1, id2])?;
    let _ = album;
    stashcc::report(id, "spam", "catatan")?;
    println!("{}", stashcc::health()?);
    Ok(())
}
```

Masa berlaku: `5m`, `1h`, `1d`, `1mo`, `forever`. Batas unduhan: `None`, atau `Some(1)`, `Some(3)`, `Some(10)`. Maksimal 50 MB, otomatis chunked di atas 4 MB.

## Dukung

Kalau stash.cc.cd membantumu, pertimbangkan mendukung pengembangnya: [donasi via Penggemar](https://penggemar.id/elkaff_void/donate).

## Lisensi

MIT © 2026 elkhaff. Lihat [LICENSE](../LICENSE).
