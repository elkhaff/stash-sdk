# stashcc for Ruby

Ruby client for [stash.cc.cd](https://stash.cc.cd) — free anonymous file sharing with no signup: upload up to 50 MB, get a short link, set expiry (5 minutes to forever) and download limits, group files into albums. Standard library only (`net/http`), no gems required. Indonesian: [README.id.md](README.id.md).

## Install

From [RubyGems.org](https://rubygems.org/gems/stashcc):

```bash
gem install stashcc
```

Or in a Gemfile: `gem "stashcc", "~> 1.0"`.

Also published to GitHub Packages as the `stashcc` gem. GitHub Packages requires authentication with a GitHub token that has `read:packages`:

```bash
bundle config set --global https://rubygems.pkg.github.com/elkhaff USERNAME:TOKEN
```

```ruby
# Gemfile
source "https://rubygems.pkg.github.com/elkhaff" do
  gem "stashcc", "1.0.0"
end
```

Or use it from source: clone the repository and point Bundler at the local folder (`gem "stashcc", path: "path/to/stash-sdk/ruby"`), or build and install the gem locally (`cd stash-sdk/ruby && gem build stashcc.gemspec && gem install ./stashcc-1.0.0.gem`).

## Quick start

```ruby
require "stashcc"

res = Stashcc.upload("photo.jpg", expiry: "1d", max_downloads: 3)
puts res["url"]           # https://f.stash.cc.cd/<id>
puts res["delete_token"]  # keep it, shown only once

data = Stashcc.download(res["id"]) # or Stashcc.download(res["id"], dest: "photo.jpg") to also save it
Stashcc.extend(res["id"], res["delete_token"], "1mo")
Stashcc.remove(res["id"], res["delete_token"])
album = Stashcc.album([id1, id2])
Stashcc.report(res["id"], "spam", "note")
puts Stashcc.health       # {"ok"=>true, "checked_at"=>"..."}
```

Server errors raise `Stashcc::Error` (with `status` when available).

## API

All methods live on the `Stashcc` module. JSON responses are returned as a `Hash` (from `JSON.parse`), exactly as the server sends them.

| Method | Description | Returns |
| --- | --- | --- |
| `Stashcc.upload(path, expiry: "1d", max_downloads: nil)` | Upload a file (max 50 MB; chunked automatically from 4 MB up). | Hash with `"id"`, `"url"`, `"dl"`, `"delete_token"` |
| `Stashcc.download(id, dest: nil)` | Download a file; also writes it to `dest` when given. | String (bytes) |
| `Stashcc.remove(id, token)` | Delete a file with its `delete_token`. | Hash |
| `Stashcc.extend(id, token, expiry)` | Extend a file's lifetime. | Hash |
| `Stashcc.album(ids)` | Combine 2–20 files into one album link. | Hash |
| `Stashcc.report(id, reason, note = "")` | Report a file. Reason: `"spam"`, `"malware"`, `"illegal"`, `"privacy"`, `"other"`. | Hash |
| `Stashcc.health` | Check service status. | Hash with `"ok"`, `"checked_at"` |

Expiry: `"5m"`, `"1h"`, `"1d"`, `"1mo"`, `"forever"`. Max downloads: `1`, `3`, `10`, or `nil` for unlimited. Max file size 50 MB.

## Encryption note

This client does plain uploads only. Client-side password encryption (AES-GCM, password never reaches the server) is available in the JavaScript SDK only — files uploaded from Ruby are not encrypted.

## Support

If stash.cc.cd helps you, consider supporting the developer: [donate via Penggemar](https://penggemar.id/elkaff_void/donate).

## License

MIT © 2026 elkhaff. See [LICENSE](../LICENSE).
