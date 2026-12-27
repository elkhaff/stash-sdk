use std::io::Write;
#[test]
fn smoke() {
    let h = stashcc::health().expect("health");
    assert_eq!(h["ok"], true, "health not ok: {h}");
    let text = format!("stash-sdk smoke rust {:?}", std::time::SystemTime::now());
    let path = std::env::temp_dir().join("stash-smoke-rust.txt");
    std::fs::File::create(&path).unwrap().write_all(text.as_bytes()).unwrap();
    let res = stashcc::upload(&path, "5m", None).expect("upload");
    let id = res["id"].as_str().unwrap().to_string();
    let token = res["delete_token"].as_str().unwrap().to_string();
    let got = stashcc::download(&id).expect("download");
    let removed = stashcc::remove(&id, &token);
    assert_eq!(String::from_utf8(got).unwrap(), text);
    removed.expect("remove");
    println!("OK rust {id}");
}
