{:ok, health} = Stashcc.health()
unless health["ok"] == true, do: raise("health not ok")
text = "stash-sdk smoke elixir #{System.system_time(:millisecond)}"
path = Path.join(System.tmp_dir!(), "stash-smoke-elixir.txt")
File.write!(path, text)
{:ok, res} = Stashcc.upload(path, expiry: "5m")
try do
  {:ok, got} = Stashcc.download(res["id"])
  unless got == text, do: raise("download mismatch: #{got}")
  IO.puts("OK elixir #{res["id"]}")
after
  Stashcc.remove(res["id"], res["delete_token"])
  File.rm(path)
end
