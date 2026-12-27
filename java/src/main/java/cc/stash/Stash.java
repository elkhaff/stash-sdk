package cc.stash;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.Duration;
import java.util.HexFormat;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Client Java untuk stash.cc.cd (stdlib {@code java.net.http} saja, tanpa dependency).
 * Java client for stash.cc.cd (standard library {@code java.net.http} only, no dependencies).
 *
 * <p>Upload biasa; enkripsi client-side dengan password hanya tersedia di SDK JavaScript.
 * Plain uploads only; client-side password encryption is JavaScript-SDK only.</p>
 *
 * <p>Desain respons: metode upload/manajemen mengembalikan JSON mentah sebagai
 * {@link String} (tanpa library JSON), {@link #download(String)} mengembalikan
 * {@code byte[]}, {@link #health()} mengembalikan JSON mentah dan
 * {@link #isHealthy()} mengembalikan {@code boolean}. Gunakan
 * {@link #field(String, String)} untuk mengambil field string sederhana seperti
 * {@code id}, {@code url}, atau {@code delete_token} dari JSON respons.
 * Response design: upload/management methods return the raw JSON as a
 * {@link String} (no JSON library needed), {@link #download(String)} returns
 * {@code byte[]}, {@link #health()} returns raw JSON and {@link #isHealthy()}
 * returns a {@code boolean}. Use {@link #field(String, String)} to pull simple
 * string fields such as {@code id}, {@code url}, or {@code delete_token} out of
 * a response.</p>
 */
public final class Stash {

    /** Alamat layanan. Service base URL. */
    public static final String BASE_URL = "https://stash.cc.cd";

    private static final String USER_AGENT = "stashcc-java/1.0";
    private static final int CHUNK_SIZE = 2 * 1024 * 1024;
    private static final int THRESHOLD = 4 * 1024 * 1024;
    private static final long MAX_SIZE = 50L * 1024 * 1024;
    private static final Set<String> EXPIRIES = Set.of("5m", "1h", "1d", "1mo", "forever");
    private static final Set<Integer> MAX_DOWNLOADS = Set.of(1, 3, 10);
    private static final Set<String> REASONS = Set.of("spam", "malware", "illegal", "privacy", "other");
    private static final SecureRandom RANDOM = new SecureRandom();
    private static final HttpClient CLIENT = HttpClient.newBuilder()
            .connectTimeout(Duration.ofSeconds(30))
            .followRedirects(HttpClient.Redirect.NORMAL)
            .build();

    private Stash() {
    }

    /** Error dari server stash. Error returned by the stash server. */
    public static class StashException extends IOException {
        private final int status;

        public StashException(String message, int status) {
            super(message);
            this.status = status;
        }

        /** Kode status HTTP. HTTP status code. */
        public int status() {
            return status;
        }
    }

    private record Multipart(byte[] body, String contentType) {
    }

    // ---- Upload -----------------------------------------------------------

    /** Upload dengan expiry {@code 1d}, tanpa batas unduhan. Upload with {@code 1d} expiry, no download limit. */
    public static String upload(Path path) throws IOException, InterruptedException {
        return upload(path, "1d", null);
    }

    /** Upload dengan expiry tertentu. Upload with a given expiry. */
    public static String upload(Path path, String expiry) throws IOException, InterruptedException {
        return upload(path, expiry, null);
    }

    /**
     * Upload file (maks 50 MB; file &ge; 4 MB diunggah per potongan 2 MB otomatis).
     * Upload a file (max 50 MB; files &ge; 4 MB are uploaded in 2 MB chunks automatically).
     *
     * @param path         file yang diunggah / file to upload
     * @param expiry       {@code 5m|1h|1d|1mo|forever}
     * @param maxDownloads {@code 1|3|10}, atau {@code null} untuk tanpa batas /
     *                     {@code 1|3|10}, or {@code null} for unlimited
     * @return JSON mentah berisi {@code id}, {@code url}, {@code dl}, {@code delete_token}
     *         (simpan tokennya, cuma muncul sekali) /
     *         raw JSON with {@code id}, {@code url}, {@code dl}, {@code delete_token}
     *         (keep the token, it is shown only once)
     */
    public static String upload(Path path, String expiry, Integer maxDownloads)
            throws IOException, InterruptedException {
        validateExpiry(expiry);
        validateMaxDownloads(maxDownloads);
        byte[] data = Files.readAllBytes(path);
        if (data.length > MAX_SIZE) {
            throw new IllegalArgumentException("file exceeds the 50 MB limit");
        }
        String name = path.getFileName() == null ? "file" : path.getFileName().toString();
        String mime = mimeType(path, name);
        String sha = sha256Hex(data);

        if (data.length < THRESHOLD) {
            Map<String, String> fields = new LinkedHashMap<>();
            fields.put("expiry", expiry);
            fields.put("sha", sha);
            if (maxDownloads != null) {
                fields.put("maxDownloads", String.valueOf(maxDownloads));
            }
            return postMultipart("/api/upload", fields, "file", name, data, mime);
        }

        byte[] raw = new byte[11];
        RANDOM.nextBytes(raw);
        String uploadId = HexFormat.of().formatHex(raw); // 22 hex char / 22 hex characters
        int total = (data.length + CHUNK_SIZE - 1) / CHUNK_SIZE;
        for (int i = 0; i < total; i++) {
            int start = i * CHUNK_SIZE;
            int end = Math.min(start + CHUNK_SIZE, data.length);
            byte[] chunk = new byte[end - start];
            System.arraycopy(data, start, chunk, 0, chunk.length);

            Map<String, String> fields = new LinkedHashMap<>();
            fields.put("uploadId", uploadId);
            fields.put("index", String.valueOf(i));
            fields.put("total", String.valueOf(total));
            if (i == 0) {
                fields.put("sha", sha);
                fields.put("expiry", expiry);
                if (maxDownloads != null) {
                    fields.put("maxDownloads", String.valueOf(maxDownloads));
                }
            }
            String res = postMultipart("/api/upload/chunk", fields, "chunk",
                    "part-" + i, chunk, "application/octet-stream");
            if (booleanField(res, "dedup")) {
                return res;
            }
        }

        String finish = "{"
                + "\"uploadId\":" + jsonString(uploadId)
                + ",\"total\":" + total
                + ",\"name\":" + jsonString(name)
                + ",\"mime\":" + jsonString(mime)
                + ",\"size\":" + data.length
                + ",\"sha\":" + jsonString(sha)
                + ",\"expiry\":" + jsonString(expiry)
                + ",\"maxDownloads\":" + (maxDownloads == null ? "null" : maxDownloads)
                + ",\"encrypted\":false"
                + ",\"origMime\":null"
                + ",\"origName\":null"
                + "}";
        return postJson("/api/upload/finish", finish);
    }

    // ---- Download / manajemen ---------------------------------------------

    /** Unduh file sebagai bytes. Download a file as bytes. */
    public static byte[] download(String id) throws IOException, InterruptedException {
        String encoded = URLEncoder.encode(id, StandardCharsets.UTF_8).replace("+", "%20");
        HttpRequest request = request(BASE_URL + "/f/" + encoded + "?raw=1").GET().build();
        HttpResponse<byte[]> response = CLIENT.send(request, HttpResponse.BodyHandlers.ofByteArray());
        if (response.statusCode() < 200 || response.statusCode() >= 300) {
            throw new StashException("stash download failed: " + response.statusCode(), response.statusCode());
        }
        return response.body();
    }

    /**
     * Hapus file pakai {@code delete_token}.
     * Delete a file with its {@code delete_token}. Returns raw JSON.
     */
    public static String remove(String id, String token) throws IOException, InterruptedException {
        return postJson("/api/delete",
                "{\"id\":" + jsonString(id) + ",\"token\":" + jsonString(token) + "}");
    }

    /** Alias {@link #remove(String, String)}. Alias of {@link #remove(String, String)}. */
    public static String delete(String id, String token) throws IOException, InterruptedException {
        return remove(id, token);
    }

    /**
     * Perpanjang masa berlaku file. Extend a file lifetime.
     * {@code expiry}: {@code 5m|1h|1d|1mo|forever}. Returns raw JSON.
     */
    public static String extend(String id, String token, String expiry)
            throws IOException, InterruptedException {
        validateExpiry(expiry);
        return postJson("/api/extend",
                "{\"id\":" + jsonString(id)
                        + ",\"token\":" + jsonString(token)
                        + ",\"expiry\":" + jsonString(expiry) + "}");
    }

    /**
     * Gabungkan 2-20 file jadi satu tautan album.
     * Combine 2-20 files into one album link. Returns raw JSON.
     */
    public static String album(List<String> ids) throws IOException, InterruptedException {
        if (ids == null || ids.size() < 2 || ids.size() > 20) {
            throw new IllegalArgumentException("album needs 2-20 file ids");
        }
        StringBuilder body = new StringBuilder("{\"ids\":[");
        for (int i = 0; i < ids.size(); i++) {
            if (i > 0) {
                body.append(',');
            }
            body.append(jsonString(ids.get(i)));
        }
        body.append("]}");
        return postJson("/api/album", body.toString());
    }

    /** Varian varargs dari {@link #album(List)}. Varargs variant of {@link #album(List)}. */
    public static String album(String... ids) throws IOException, InterruptedException {
        return album(List.of(ids));
    }

    /** Laporkan file. Report a file. {@code reason}: {@code spam|malware|illegal|privacy|other}. */
    public static String report(String id, String reason) throws IOException, InterruptedException {
        return report(id, reason, "");
    }

    /** Laporkan file dengan catatan. Report a file with a note. Returns raw JSON. */
    public static String report(String id, String reason, String note)
            throws IOException, InterruptedException {
        if (!REASONS.contains(reason)) {
            throw new IllegalArgumentException("reason must be spam|malware|illegal|privacy|other");
        }
        return postJson("/api/report",
                "{\"id\":" + jsonString(id)
                        + ",\"reason\":" + jsonString(reason)
                        + ",\"note\":" + jsonString(note == null ? "" : note) + "}");
    }

    /**
     * Cek status layanan. Check service status.
     *
     * @return JSON mentah {@code {"ok":true,"checked_at":"..."}} / raw JSON
     */
    public static String health() throws IOException, InterruptedException {
        return send(request(BASE_URL + "/api/health").GET().build());
    }

    /** {@code true} bila layanan sehat. {@code true} when the service is healthy. */
    public static boolean isHealthy() throws IOException, InterruptedException {
        return booleanField(health(), "ok");
    }

    // ---- Helper JSON sederhana / simple JSON helpers -----------------------

    /**
     * Ambil field string sederhana dari JSON respons (mis. {@code id}, {@code url},
     * {@code delete_token}); {@code null} bila tidak ada. Ini parser kecil untuk
     * field datar, bukan parser JSON umum.
     * Read a simple string field from a response JSON (e.g. {@code id}, {@code url},
     * {@code delete_token}); {@code null} when absent. This is a small flat-field
     * reader, not a general JSON parser.
     */
    public static String field(String json, String name) {
        if (json == null) {
            return null;
        }
        Pattern pattern = Pattern.compile(
                "\"" + Pattern.quote(name) + "\"\\s*:\\s*\"");
        Matcher matcher = pattern.matcher(json);
        if (!matcher.find()) {
            return null;
        }
        StringBuilder out = new StringBuilder();
        int i = matcher.end();
        while (i < json.length()) {
            char c = json.charAt(i++);
            if (c == '"') {
                return out.toString();
            }
            if (c == '\\' && i < json.length()) {
                char esc = json.charAt(i++);
                switch (esc) {
                    case '"' -> out.append('"');
                    case '\\' -> out.append('\\');
                    case '/' -> out.append('/');
                    case 'b' -> out.append('\b');
                    case 'f' -> out.append('\f');
                    case 'n' -> out.append('\n');
                    case 'r' -> out.append('\r');
                    case 't' -> out.append('\t');
                    case 'u' -> {
                        if (i + 4 <= json.length()) {
                            try {
                                out.append((char) Integer.parseInt(json.substring(i, i + 4), 16));
                            } catch (NumberFormatException ignored) {
                                // abaikan escape rusak / ignore malformed escape
                            }
                            i += 4;
                        }
                    }
                    default -> out.append(esc);
                }
            } else {
                out.append(c);
            }
        }
        return null;
    }

    private static boolean booleanField(String json, String name) {
        return json != null && Pattern.compile(
                "\"" + Pattern.quote(name) + "\"\\s*:\\s*true").matcher(json).find();
    }

    private static String jsonString(String value) {
        StringBuilder out = new StringBuilder("\"");
        for (int i = 0; i < value.length(); i++) {
            char c = value.charAt(i);
            switch (c) {
                case '"' -> out.append("\\\"");
                case '\\' -> out.append("\\\\");
                case '\b' -> out.append("\\b");
                case '\f' -> out.append("\\f");
                case '\n' -> out.append("\\n");
                case '\r' -> out.append("\\r");
                case '\t' -> out.append("\\t");
                default -> {
                    if (c < 0x20) {
                        out.append(String.format("\\u%04x", (int) c));
                    } else {
                        out.append(c);
                    }
                }
            }
        }
        return out.append('"').toString();
    }

    // ---- HTTP ---------------------------------------------------------------

    private static HttpRequest.Builder request(String url) {
        return HttpRequest.newBuilder(URI.create(url))
                .header("User-Agent", USER_AGENT)
                .timeout(Duration.ofSeconds(180));
    }

    private static String send(HttpRequest request) throws IOException, InterruptedException {
        HttpResponse<String> response = CLIENT.send(request, HttpResponse.BodyHandlers.ofString());
        String body = response.body() == null ? "" : response.body();
        if (response.statusCode() < 200 || response.statusCode() >= 300) {
            String message = field(body, "message");
            throw new StashException(
                    message != null && !message.isEmpty()
                            ? message
                            : "stash request failed: " + response.statusCode(),
                    response.statusCode());
        }
        return body;
    }

    private static String postJson(String path, String json) throws IOException, InterruptedException {
        HttpRequest request = request(BASE_URL + path)
                .header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(json, StandardCharsets.UTF_8))
                .build();
        return send(request);
    }

    private static String postMultipart(String path, Map<String, String> fields, String fileField,
                                        String filename, byte[] content, String mime)
            throws IOException, InterruptedException {
        Multipart multipart = buildMultipart(fields, fileField, filename, content, mime);
        HttpRequest request = request(BASE_URL + path)
                .header("Content-Type", multipart.contentType())
                .POST(HttpRequest.BodyPublishers.ofByteArray(multipart.body()))
                .build();
        return send(request);
    }

    private static Multipart buildMultipart(Map<String, String> fields, String fileField,
                                            String filename, byte[] content, String mime)
            throws IOException {
        byte[] raw = new byte[16];
        RANDOM.nextBytes(raw);
        String boundary = "----stashcc" + HexFormat.of().formatHex(raw);
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        for (Map.Entry<String, String> field : fields.entrySet()) {
            out.writeBytes(("--" + boundary + "\r\n"
                    + "Content-Disposition: form-data; name=\"" + field.getKey() + "\"\r\n\r\n"
                    + field.getValue() + "\r\n").getBytes(StandardCharsets.UTF_8));
        }
        String safeName = filename.replace("\"", "").replace("\r", "").replace("\n", "");
        out.writeBytes(("--" + boundary + "\r\n"
                + "Content-Disposition: form-data; name=\"" + fileField
                + "\"; filename=\"" + safeName + "\"\r\n"
                + "Content-Type: " + mime + "\r\n\r\n").getBytes(StandardCharsets.UTF_8));
        out.writeBytes(content);
        out.writeBytes(("\r\n--" + boundary + "--\r\n").getBytes(StandardCharsets.UTF_8));
        return new Multipart(out.toByteArray(), "multipart/form-data; boundary=" + boundary);
    }

    // ---- Util ---------------------------------------------------------------

    private static void validateExpiry(String expiry) {
        if (!EXPIRIES.contains(expiry)) {
            throw new IllegalArgumentException("expiry must be 5m|1h|1d|1mo|forever");
        }
    }

    private static void validateMaxDownloads(Integer maxDownloads) {
        if (maxDownloads != null && !MAX_DOWNLOADS.contains(maxDownloads)) {
            throw new IllegalArgumentException("maxDownloads must be 1, 3, 10 or null");
        }
    }

    private static String sha256Hex(byte[] data) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(data));
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException("SHA-256 unavailable", e);
        }
    }

    private static String mimeType(Path path, String name) {
        try {
            String probed = Files.probeContentType(path);
            if (probed != null) {
                return probed;
            }
        } catch (IOException ignored) {
            // lanjut ke tebakan ekstensi / fall through to the extension guess
        }
        int dot = name.lastIndexOf('.');
        String ext = dot >= 0 ? name.substring(dot + 1).toLowerCase(Locale.ROOT) : "";
        return switch (ext) {
            case "jpg", "jpeg" -> "image/jpeg";
            case "png" -> "image/png";
            case "gif" -> "image/gif";
            case "webp" -> "image/webp";
            case "svg" -> "image/svg+xml";
            case "mp4" -> "video/mp4";
            case "webm" -> "video/webm";
            case "mp3" -> "audio/mpeg";
            case "wav" -> "audio/wav";
            case "pdf" -> "application/pdf";
            case "zip" -> "application/zip";
            case "txt", "md", "log" -> "text/plain";
            case "json" -> "application/json";
            default -> "application/octet-stream";
        };
    }
}
