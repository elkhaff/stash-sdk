// stashcc — C# client for stash.cc.cd / client C# untuk stash.cc.cd.
// Plain uploads only: client-side password encryption is JavaScript-SDK only.
// Upload biasa saja: enkripsi password client-side hanya ada di SDK JavaScript.

using System.Net.Http.Headers;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace StashCc;

/// <summary>
/// Error returned by the stash server. / Error dari server stash.
/// </summary>
public sealed class StashException : Exception
{
    /// <summary>HTTP status code, when available. / Kode status HTTP, bila ada.</summary>
    public int? StatusCode { get; }

    public StashException(string message, int? statusCode = null)
        : base(message)
    {
        StatusCode = statusCode;
    }
}

/// <summary>
/// Client for stash.cc.cd (HttpClient + System.Text.Json, no extra packages).
/// Client untuk stash.cc.cd (HttpClient + System.Text.Json, tanpa paket tambahan).
/// Methods returning <see cref="JsonElement"/> give the server JSON as-is
/// (e.g. upload: id, url, dl, delete_token).
/// Method yang mengembalikan <see cref="JsonElement"/> memberi JSON server apa
/// adanya (mis. upload: id, url, dl, delete_token).
/// </summary>
public sealed class StashClient : IDisposable
{
    /// <summary>Base URL of the service. / URL dasar layanan.</summary>
    public const string BaseUrl = "https://stash.cc.cd";

    private const string UserAgent = "stashcc-csharp/1.0";
    private const int ChunkSize = 2 * 1024 * 1024;
    private const int Threshold = 4 * 1024 * 1024;
    private const int MaxSize = 50 * 1024 * 1024;

    private static readonly HashSet<string> Expiries =
        new() { "5m", "1h", "1d", "1mo", "forever" };
    private static readonly HashSet<string> Reasons =
        new() { "spam", "malware", "illegal", "privacy", "other" };

    private readonly HttpClient _http;
    private readonly bool _ownsHttp;

    /// <summary>
    /// Create a client; pass your own HttpClient to control timeouts/proxy.
    /// Buat client; berikan HttpClient sendiri untuk mengatur timeout/proxy.
    /// </summary>
    public StashClient(HttpClient? httpClient = null)
    {
        _ownsHttp = httpClient is null;
        _http = httpClient ?? new HttpClient { Timeout = TimeSpan.FromSeconds(180) };
    }

    public void Dispose()
    {
        if (_ownsHttp)
        {
            _http.Dispose();
        }
    }

    /// <summary>
    /// Upload a file (max 50 MB; chunked automatically from 4 MB up).
    /// expiry: 5m|1h|1d|1mo|forever. maxDownloads: 1|3|10 or null (unlimited).
    /// Result contains id, url, dl, delete_token (keep it, shown only once).
    /// Upload file (maks 50 MB; otomatis chunked mulai 4 MB).
    /// expiry: 5m|1h|1d|1mo|forever. maxDownloads: 1|3|10 atau null (tanpa batas).
    /// Hasil berisi id, url, dl, delete_token (simpan, cuma muncul sekali).
    /// </summary>
    public async Task<JsonElement> UploadAsync(
        string path,
        string expiry = "1d",
        int? maxDownloads = null,
        CancellationToken cancellationToken = default)
    {
        byte[] data = await File.ReadAllBytesAsync(path, cancellationToken)
            .ConfigureAwait(false);
        return await UploadAsync(data, Path.GetFileName(path), expiry, maxDownloads, cancellationToken)
            .ConfigureAwait(false);
    }

    /// <summary>
    /// Upload raw bytes under the given file name. Same options as the path overload.
    /// Upload bytes mentah dengan nama file yang diberikan. Opsi sama seperti overload path.
    /// </summary>
    public async Task<JsonElement> UploadAsync(
        byte[] data,
        string fileName,
        string expiry = "1d",
        int? maxDownloads = null,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(data);
        ArgumentException.ThrowIfNullOrWhiteSpace(fileName);
        ValidateExpiry(expiry);
        ValidateMaxDownloads(maxDownloads);
        if (data.Length > MaxSize)
        {
            throw new ArgumentException("File exceeds the 50 MB limit. / File melebihi batas 50 MB.", nameof(data));
        }

        string name = Path.GetFileName(fileName);
        string mime = GuessMime(name);
        string sha = Convert.ToHexString(SHA256.HashData(data)).ToLowerInvariant();

        // Small file: single-shot multipart. / File kecil: multipart sekali kirim.
        if (data.Length < Threshold)
        {
            using var form = new MultipartFormDataContent();
            form.Add(new StringContent(expiry), "expiry");
            form.Add(new StringContent(sha), "sha");
            if (maxDownloads is not null)
            {
                form.Add(new StringContent(maxDownloads.Value.ToString()), "maxDownloads");
            }
            form.Add(FileContent(data, mime), "file", name);
            return await SendJsonAsync(HttpMethod.Post, "/api/upload", form, cancellationToken)
                .ConfigureAwait(false);
        }

        // Large file: 2 MB chunks, then finish. / File besar: chunk 2 MB, lalu finish.
        string uploadId = Guid.NewGuid().ToString("N")[..22];
        int total = (data.Length + ChunkSize - 1) / ChunkSize;
        for (int i = 0; i < total; i++)
        {
            int offset = i * ChunkSize;
            int length = Math.Min(ChunkSize, data.Length - offset);
            var chunk = new byte[length];
            Array.Copy(data, offset, chunk, 0, length);

            using var form = new MultipartFormDataContent();
            form.Add(new StringContent(uploadId), "uploadId");
            form.Add(new StringContent(i.ToString()), "index");
            form.Add(new StringContent(total.ToString()), "total");
            if (i == 0)
            {
                form.Add(new StringContent(sha), "sha");
                form.Add(new StringContent(expiry), "expiry");
                if (maxDownloads is not null)
                {
                    form.Add(new StringContent(maxDownloads.Value.ToString()), "maxDownloads");
                }
            }
            form.Add(FileContent(chunk, "application/octet-stream"), "chunk", $"part-{i}");

            JsonElement res = await SendJsonAsync(HttpMethod.Post, "/api/upload/chunk", form, cancellationToken)
                .ConfigureAwait(false);
            // Server already has this file: done early. / Server sudah punya file ini: selesai lebih awal.
            if (res.ValueKind == JsonValueKind.Object
                && res.TryGetProperty("dedup", out JsonElement dedup)
                && dedup.ValueKind == JsonValueKind.True)
            {
                return res;
            }
        }

        var payload = new JsonObject
        {
            ["uploadId"] = uploadId,
            ["total"] = total,
            ["name"] = name,
            ["mime"] = mime,
            ["size"] = data.Length,
            ["sha"] = sha,
            ["expiry"] = expiry,
            ["maxDownloads"] = maxDownloads.HasValue ? JsonValue.Create(maxDownloads.Value) : null,
            ["encrypted"] = false,
            ["origMime"] = null,
            ["origName"] = null,
        };
        return await PostJsonAsync("/api/upload/finish", payload, cancellationToken)
            .ConfigureAwait(false);
    }

    /// <summary>
    /// Download a file by id; also writes it to dest when given.
    /// Unduh file berdasarkan id; sekalian ditulis ke dest bila diisi.
    /// </summary>
    public async Task<byte[]> DownloadAsync(
        string id,
        string? dest = null,
        CancellationToken cancellationToken = default)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(id);
        using var request = NewRequest(HttpMethod.Get, $"/f/{Uri.EscapeDataString(id)}?raw=1");
        using HttpResponseMessage response = await _http
            .SendAsync(request, cancellationToken).ConfigureAwait(false);
        if (!response.IsSuccessStatusCode)
        {
            throw new StashException(
                $"stash download failed: {(int)response.StatusCode}", (int)response.StatusCode);
        }
        byte[] data = await response.Content.ReadAsByteArrayAsync(cancellationToken)
            .ConfigureAwait(false);
        if (dest is not null)
        {
            await File.WriteAllBytesAsync(dest, data, cancellationToken).ConfigureAwait(false);
        }
        return data;
    }

    /// <summary>
    /// Delete a file with its delete_token. / Hapus file pakai delete_token.
    /// </summary>
    public Task<JsonElement> RemoveAsync(
        string id, string token, CancellationToken cancellationToken = default)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(id);
        ArgumentException.ThrowIfNullOrWhiteSpace(token);
        return PostJsonAsync("/api/delete",
            new JsonObject { ["id"] = id, ["token"] = token }, cancellationToken);
    }

    /// <summary>
    /// Extend a file lifetime (5m|1h|1d|1mo|forever).
    /// Perpanjang masa berlaku file (5m|1h|1d|1mo|forever).
    /// </summary>
    public Task<JsonElement> ExtendAsync(
        string id, string token, string expiry, CancellationToken cancellationToken = default)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(id);
        ArgumentException.ThrowIfNullOrWhiteSpace(token);
        ValidateExpiry(expiry);
        return PostJsonAsync("/api/extend",
            new JsonObject { ["id"] = id, ["token"] = token, ["expiry"] = expiry },
            cancellationToken);
    }

    /// <summary>
    /// Combine 2-20 files into one album link.
    /// Gabungkan 2-20 file jadi satu tautan album.
    /// </summary>
    public Task<JsonElement> AlbumAsync(
        IEnumerable<string> ids, CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(ids);
        var list = ids.ToList();
        if (list.Count is < 2 or > 20)
        {
            throw new ArgumentException(
                "Album needs 2-20 file ids. / Album butuh 2-20 id file.", nameof(ids));
        }
        var array = new JsonArray();
        foreach (string id in list)
        {
            array.Add(JsonValue.Create(id));
        }
        return PostJsonAsync("/api/album", new JsonObject { ["ids"] = array }, cancellationToken);
    }

    /// <summary>
    /// Report a file. reason: spam|malware|illegal|privacy|other.
    /// Laporkan file. reason: spam|malware|illegal|privacy|other.
    /// </summary>
    public Task<JsonElement> ReportAsync(
        string id, string reason, string note = "", CancellationToken cancellationToken = default)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(id);
        if (!Reasons.Contains(reason))
        {
            throw new ArgumentException(
                "reason must be spam|malware|illegal|privacy|other.", nameof(reason));
        }
        return PostJsonAsync("/api/report",
            new JsonObject { ["id"] = id, ["reason"] = reason, ["note"] = note ?? "" },
            cancellationToken);
    }

    /// <summary>
    /// Check service status: { ok, checked_at }.
    /// Cek status layanan: { ok, checked_at }.
    /// </summary>
    public Task<JsonElement> HealthAsync(CancellationToken cancellationToken = default) =>
        SendJsonAsync(HttpMethod.Get, "/api/health", null, cancellationToken);

    // --- helpers / pembantu ---

    private HttpRequestMessage NewRequest(HttpMethod method, string path, HttpContent? content = null)
    {
        var request = new HttpRequestMessage(method, BaseUrl + path) { Content = content };
        // A custom User-Agent is required by the server. / User-Agent sendiri wajib dari server.
        request.Headers.UserAgent.ParseAdd(UserAgent);
        return request;
    }

    private Task<JsonElement> PostJsonAsync(
        string path, JsonObject payload, CancellationToken cancellationToken)
    {
        var content = new StringContent(
            payload.ToJsonString(), Encoding.UTF8, "application/json");
        return SendJsonAsync(HttpMethod.Post, path, content, cancellationToken);
    }

    private async Task<JsonElement> SendJsonAsync(
        HttpMethod method, string path, HttpContent? content, CancellationToken cancellationToken)
    {
        using var request = NewRequest(method, path, content);
        using HttpResponseMessage response = await _http
            .SendAsync(request, cancellationToken).ConfigureAwait(false);
        string body = await response.Content.ReadAsStringAsync(cancellationToken)
            .ConfigureAwait(false);

        if (!response.IsSuccessStatusCode)
        {
            throw new StashException(ErrorMessage(body, (int)response.StatusCode),
                (int)response.StatusCode);
        }
        if (string.IsNullOrWhiteSpace(body))
        {
            return default;
        }
        using JsonDocument doc = JsonDocument.Parse(body);
        // Clone so the element outlives the document. / Clone agar element hidup melewati document.
        return doc.RootElement.Clone();
    }

    private static string ErrorMessage(string body, int status)
    {
        try
        {
            using JsonDocument doc = JsonDocument.Parse(body);
            if (doc.RootElement.ValueKind == JsonValueKind.Object
                && doc.RootElement.TryGetProperty("message", out JsonElement message)
                && message.ValueKind == JsonValueKind.String
                && !string.IsNullOrWhiteSpace(message.GetString()))
            {
                return message.GetString()!;
            }
        }
        catch (JsonException)
        {
            // Fall through to the raw body / status. / Lanjut ke body mentah / status.
        }
        return string.IsNullOrWhiteSpace(body)
            ? $"stash request failed: {status}"
            : body;
    }

    private static ByteArrayContent FileContent(byte[] data, string mime)
    {
        var content = new ByteArrayContent(data);
        content.Headers.ContentType = new MediaTypeHeaderValue(mime);
        return content;
    }

    private static void ValidateExpiry(string expiry)
    {
        if (!Expiries.Contains(expiry))
        {
            throw new ArgumentException(
                "expiry must be 5m|1h|1d|1mo|forever.", nameof(expiry));
        }
    }

    private static void ValidateMaxDownloads(int? maxDownloads)
    {
        if (maxDownloads is not null and not (1 or 3 or 10))
        {
            throw new ArgumentException(
                "maxDownloads must be 1, 3, 10 or null.", nameof(maxDownloads));
        }
    }

    // Small extension map; unknown types fall back to octet-stream.
    // Peta ekstensi kecil; tipe tak dikenal jatuh ke octet-stream.
    private static string GuessMime(string fileName) =>
        Path.GetExtension(fileName).ToLowerInvariant() switch
        {
            ".jpg" or ".jpeg" => "image/jpeg",
            ".png" => "image/png",
            ".gif" => "image/gif",
            ".webp" => "image/webp",
            ".avif" => "image/avif",
            ".svg" => "image/svg+xml",
            ".mp4" => "video/mp4",
            ".webm" => "video/webm",
            ".mov" => "video/quicktime",
            ".mp3" => "audio/mpeg",
            ".wav" => "audio/wav",
            ".ogg" => "audio/ogg",
            ".pdf" => "application/pdf",
            ".zip" => "application/zip",
            ".txt" => "text/plain",
            ".md" => "text/markdown",
            ".json" => "application/json",
            ".html" => "text/html",
            ".csv" => "text/csv",
            _ => "application/octet-stream",
        };
}
