using StashCc;
using var stash = new StashClient();
var health = await stash.HealthAsync();
if (!health.GetProperty("ok").GetBoolean()) throw new Exception("health not ok");
string text = "stash-sdk smoke csharp " + DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
string path = Path.Combine(Path.GetTempPath(), "stash-smoke-csharp.txt");
await File.WriteAllTextAsync(path, text);
var res = await stash.UploadAsync(path, expiry: "5m");
string id = res.GetProperty("id").GetString()!;
string token = res.GetProperty("delete_token").GetString()!;
try {
    string got = System.Text.Encoding.UTF8.GetString(await stash.DownloadAsync(id));
    if (got != text) throw new Exception("download mismatch: " + got);
    Console.WriteLine($"OK csharp {id}");
} finally { await stash.RemoveAsync(id, token); File.Delete(path); }
