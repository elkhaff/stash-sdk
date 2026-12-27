# stashcc for Rust

**English** · [Bahasa Indonesia](README.id.md)

Rust client for [stash.cc.cd](https://stash.cc.cd) (ureq + serde_json). Plain uploads; client-side password encryption is JavaScript-SDK only.

Published on [crates.io](https://crates.io/crates/stashcc):

```bash
cargo add stashcc
```

Or in `Cargo.toml`: `stashcc = "1.0.0"`.

```rust
use std::path::Path;

fn main() -> stashcc::Result<()> {
    let res = stashcc::upload(Path::new("photo.jpg"), "1d", Some(3))?;
    println!("{}", res["url"]);          // https://f.stash.cc.cd/<id>
    println!("{}", res["delete_token"]); // keep it, shown only once

    let id = res["id"].as_str().unwrap();
    let token = res["delete_token"].as_str().unwrap();
    let data = stashcc::download(id)?;
    let _ = data;
    stashcc::extend(id, token, "1mo")?;
    stashcc::remove(id, token)?;
    let album = stashcc::album(&[id1, id2])?;
    let _ = album;
    stashcc::report(id, "spam", "note")?;
    println!("{}", stashcc::health()?);
    Ok(())
}
```

Expiry: `5m`, `1h`, `1d`, `1mo`, `forever`. Max downloads: `None`, or `Some(1)`, `Some(3)`, `Some(10)`. Max file size 50 MB, chunked automatically above 4 MB.

## Support

If stash.cc.cd helps you, consider supporting the developer: [donate via Penggemar](https://penggemar.id/elkaff_void/donate).

## License

MIT © 2026 elkhaff. See [LICENSE](../LICENSE).
