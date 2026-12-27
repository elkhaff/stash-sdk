# stashcc for Elixir

Elixir client for [stash.cc.cd](https://stash.cc.cd) — free anonymous file sharing with no signup: upload up to 50 MB, get a short link, set expiry (5 minutes to forever) and download limits, group files into albums. Zero Hex dependencies: HTTP uses `:httpc` (OTP `inets`/`ssl`), hashing uses `:crypto`, JSON uses the built-in `:json` module from OTP 27. Indonesian: [README.id.md](README.id.md).

> Plain uploads only. Client-side password encryption is available in the [JavaScript SDK](../javascript/) only — this client does not encrypt.

## Install

From [Hex.pm](https://hex.pm/packages/stashcc), add to your `mix.exs`:

```elixir
defp deps do
  [
    {:stashcc, "~> 1.0"}
  ]
end
```

Or use it as a git dependency:

```elixir
{:stashcc, git: "https://github.com/elkhaff/stash-sdk.git", sparse: "elixir"}
```

Requires Elixir `~> 1.17`. OTP 27 is recommended: on older OTP versions requests still work (a small built-in JSON encoder is used), but responses come back as raw JSON strings instead of decoded maps.

## Quick start

```elixir
{:ok, res} = Stashcc.upload("photo.jpg", expiry: "1d", max_downloads: 3)
IO.puts(res["url"])           # https://f.stash.cc.cd/<id>
IO.puts(res["delete_token"])  # keep it, shown only once

{:ok, bytes} = Stashcc.download(res["id"])
File.write!("copy.jpg", bytes)

{:ok, _} = Stashcc.extend(res["id"], res["delete_token"], "1mo")
{:ok, album} = Stashcc.album([res["id"], other_id])
{:ok, _} = Stashcc.report(res["id"], "spam", "note")
{:ok, health} = Stashcc.health()  # %{"ok" => true, "checked_at" => "..."}
{:ok, _} = Stashcc.remove(res["id"], res["delete_token"])
```

## API

All functions are in the `Stashcc` module and return `{:ok, result}` or `{:error, reason}`. HTTP failures return `{:error, {:http, status, body}}`; invalid arguments return atoms like `{:error, :invalid_expiry}`.

| Function | Description |
| --- | --- |
| `upload(path, opts \\ [])` | Upload a file. Options `:expiry`, `:max_downloads`. Returns `%{"id" => _, "url" => _, "dl" => _, "delete_token" => _}`. |
| `download(id)` | Download a file, returns `{:ok, bytes}`. |
| `remove(id, token)` | Delete a file with its `delete_token`. |
| `extend(id, token, expiry)` | Extend a file's lifetime. |
| `album(ids)` | Combine 2–20 file ids into one album link. |
| `report(id, reason, note \\ "")` | Report a file: `"spam"`, `"malware"`, `"illegal"`, `"privacy"`, `"other"`. |
| `health()` | Service status: `%{"ok" => boolean, "checked_at" => string}`. |

Expiry: `"5m"`, `"1h"`, `"1d"`, `"1mo"`, `"forever"` (default `"1d"`). Max downloads: `1`, `3`, `10`, or omit for unlimited. Max file size 50 MB; files of 4 MB and up are uploaded automatically in 2 MB chunks (with server-side dedup by SHA-256).

Full API docs: https://stash.cc.cd/docs

## Support

If stash.cc.cd helps you, consider supporting the developer: [donate via Penggemar](https://penggemar.id/elkaff_void/donate).

## License

MIT © 2026 elkhaff. See [LICENSE](../LICENSE).
