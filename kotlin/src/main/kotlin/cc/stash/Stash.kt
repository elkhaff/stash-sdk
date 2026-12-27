package cc.stash

import java.io.ByteArrayOutputStream
import java.io.IOException
import java.net.URI
import java.net.URLEncoder
import java.net.http.HttpClient
import java.net.http.HttpRequest
import java.net.http.HttpResponse
import java.nio.charset.StandardCharsets
import java.nio.file.Files
import java.nio.file.Path
import java.security.MessageDigest
import java.security.SecureRandom
import java.time.Duration
import java.util.HexFormat
import java.util.Locale
import java.util.regex.Pattern

/**
 * Error dari server stash. Error returned by the stash server.
 *
 * @property status kode status HTTP / HTTP status code
 */
class StashException(message: String, val status: Int) : IOException(message)

/**
 * Client Kotlin untuk stash.cc.cd (`java.net.http` saja, tanpa dependency eksternal).
 * Kotlin client for stash.cc.cd (`java.net.http` only, no external dependencies).
 *
 * Upload biasa; enkripsi client-side dengan password hanya tersedia di SDK JavaScript.
 * Plain uploads only; client-side password encryption is JavaScript-SDK only.
 *
 * Desain respons: metode upload/manajemen mengembalikan JSON mentah sebagai
 * [String] (tanpa library JSON), [download] mengembalikan [ByteArray],
 * [health] mengembalikan JSON mentah dan [isHealthy] mengembalikan [Boolean].
 * Gunakan [field] untuk mengambil field string sederhana seperti `id`, `url`,
 * atau `delete_token` dari JSON respons.
 * Response design: upload/management methods return the raw JSON as a [String]
 * (no JSON library needed), [download] returns a [ByteArray], [health] returns
 * raw JSON and [isHealthy] returns a [Boolean]. Use [field] to pull simple
 * string fields such as `id`, `url`, or `delete_token` out of a response.
 */
object Stash {

    /** Alamat layanan. Service base URL. */
    const val BASE_URL: String = "https://stash.cc.cd"

    private const val USER_AGENT = "stashcc-kotlin/1.0"
    private const val CHUNK_SIZE = 2 * 1024 * 1024
    private const val THRESHOLD = 4 * 1024 * 1024
    private const val MAX_SIZE = 50L * 1024 * 1024
    private val EXPIRIES = setOf("5m", "1h", "1d", "1mo", "forever")
    private val MAX_DOWNLOADS = setOf(1, 3, 10)
    private val REASONS = setOf("spam", "malware", "illegal", "privacy", "other")
    private val random = SecureRandom()
    private val client: HttpClient = HttpClient.newBuilder()
        .connectTimeout(Duration.ofSeconds(30))
        .followRedirects(HttpClient.Redirect.NORMAL)
        .build()

    private class Multipart(val body: ByteArray, val contentType: String)

    // ---- Upload -----------------------------------------------------------

    /**
     * Upload file (maks 50 MB; file >= 4 MB diunggah per potongan 2 MB otomatis).
     * Upload a file (max 50 MB; files >= 4 MB are uploaded in 2 MB chunks automatically).
     *
     * @param path file yang diunggah / file to upload
     * @param expiry `5m|1h|1d|1mo|forever`
     * @param maxDownloads `1|3|10`, atau `null` untuk tanpa batas /
     * `1|3|10`, or `null` for unlimited
     * @return JSON mentah berisi `id`, `url`, `dl`, `delete_token` (simpan tokennya,
     * cuma muncul sekali) / raw JSON with `id`, `url`, `dl`, `delete_token`
     * (keep the token, it is shown only once)
     */
    @JvmStatic
    @JvmOverloads
    fun upload(path: Path, expiry: String = "1d", maxDownloads: Int? = null): String {
        validateExpiry(expiry)
        validateMaxDownloads(maxDownloads)
        val data = Files.readAllBytes(path)
        require(data.size.toLong() <= MAX_SIZE) { "file exceeds the 50 MB limit" }
        val name = path.fileName?.toString() ?: "file"
        val mime = mimeType(path, name)
        val sha = sha256Hex(data)

        if (data.size < THRESHOLD) {
            val fields = linkedMapOf("expiry" to expiry, "sha" to sha)
            if (maxDownloads != null) {
                fields["maxDownloads"] = maxDownloads.toString()
            }
            return postMultipart("/api/upload", fields, "file", name, data, mime)
        }

        val raw = ByteArray(11)
        random.nextBytes(raw)
        val uploadId = HexFormat.of().formatHex(raw) // 22 hex char / 22 hex characters
        val total = (data.size + CHUNK_SIZE - 1) / CHUNK_SIZE
        for (i in 0 until total) {
            val start = i * CHUNK_SIZE
            val end = minOf(start + CHUNK_SIZE, data.size)
            val chunk = data.copyOfRange(start, end)

            val fields = linkedMapOf(
                "uploadId" to uploadId,
                "index" to i.toString(),
                "total" to total.toString()
            )
            if (i == 0) {
                fields["sha"] = sha
                fields["expiry"] = expiry
                if (maxDownloads != null) {
                    fields["maxDownloads"] = maxDownloads.toString()
                }
            }
            val res = postMultipart(
                "/api/upload/chunk", fields, "chunk",
                "part-$i", chunk, "application/octet-stream"
            )
            if (booleanField(res, "dedup")) {
                return res
            }
        }

        val finish = "{" +
            "\"uploadId\":" + jsonString(uploadId) +
            ",\"total\":" + total +
            ",\"name\":" + jsonString(name) +
            ",\"mime\":" + jsonString(mime) +
            ",\"size\":" + data.size +
            ",\"sha\":" + jsonString(sha) +
            ",\"expiry\":" + jsonString(expiry) +
            ",\"maxDownloads\":" + (maxDownloads?.toString() ?: "null") +
            ",\"encrypted\":false" +
            ",\"origMime\":null" +
            ",\"origName\":null" +
            "}"
        return postJson("/api/upload/finish", finish)
    }

    // ---- Download / manajemen ---------------------------------------------

    /** Unduh file sebagai bytes. Download a file as bytes. */
    @JvmStatic
    fun download(id: String): ByteArray {
        val encoded = URLEncoder.encode(id, StandardCharsets.UTF_8).replace("+", "%20")
        val request = request("$BASE_URL/f/$encoded?raw=1").GET().build()
        val response = client.send(request, HttpResponse.BodyHandlers.ofByteArray())
        if (response.statusCode() < 200 || response.statusCode() >= 300) {
            throw StashException(
                "stash download failed: " + response.statusCode(), response.statusCode()
            )
        }
        return response.body()
    }

    /**
     * Hapus file pakai `delete_token`.
     * Delete a file with its `delete_token`. Returns raw JSON.
     */
    @JvmStatic
    fun remove(id: String, token: String): String =
        postJson("/api/delete", "{\"id\":" + jsonString(id) + ",\"token\":" + jsonString(token) + "}")

    /** Alias [remove]. Alias of [remove]. */
    @JvmStatic
    fun delete(id: String, token: String): String = remove(id, token)

    /**
     * Perpanjang masa berlaku file. Extend a file lifetime.
     * `expiry`: `5m|1h|1d|1mo|forever`. Returns raw JSON.
     */
    @JvmStatic
    fun extend(id: String, token: String, expiry: String): String {
        validateExpiry(expiry)
        return postJson(
            "/api/extend",
            "{\"id\":" + jsonString(id) +
                ",\"token\":" + jsonString(token) +
                ",\"expiry\":" + jsonString(expiry) + "}"
        )
    }

    /**
     * Gabungkan 2-20 file jadi satu tautan album.
     * Combine 2-20 files into one album link. Returns raw JSON.
     */
    @JvmStatic
    fun album(ids: List<String>): String {
        require(ids.size in 2..20) { "album needs 2-20 file ids" }
        val body = StringBuilder("{\"ids\":[")
        for ((index, id) in ids.withIndex()) {
            if (index > 0) {
                body.append(',')
            }
            body.append(jsonString(id))
        }
        body.append("]}")
        return postJson("/api/album", body.toString())
    }

    /** Varian vararg dari [album]. Vararg variant of [album]. */
    @JvmStatic
    fun album(vararg ids: String): String = album(ids.toList())

    /**
     * Laporkan file. Report a file.
     * `reason`: `spam|malware|illegal|privacy|other`. Returns raw JSON.
     */
    @JvmStatic
    @JvmOverloads
    fun report(id: String, reason: String, note: String = ""): String {
        require(reason in REASONS) { "reason must be spam|malware|illegal|privacy|other" }
        return postJson(
            "/api/report",
            "{\"id\":" + jsonString(id) +
                ",\"reason\":" + jsonString(reason) +
                ",\"note\":" + jsonString(note) + "}"
        )
    }

    /**
     * Cek status layanan. Check service status.
     *
     * @return JSON mentah `{"ok":true,"checked_at":"..."}` / raw JSON
     */
    @JvmStatic
    fun health(): String = send(request("$BASE_URL/api/health").GET().build())

    /** `true` bila layanan sehat. `true` when the service is healthy. */
    @JvmStatic
    fun isHealthy(): Boolean = booleanField(health(), "ok")

    // ---- Helper JSON sederhana / simple JSON helpers -----------------------

    /**
     * Ambil field string sederhana dari JSON respons (mis. `id`, `url`,
     * `delete_token`); `null` bila tidak ada. Ini parser kecil untuk field datar,
     * bukan parser JSON umum.
     * Read a simple string field from a response JSON (e.g. `id`, `url`,
     * `delete_token`); `null` when absent. This is a small flat-field reader,
     * not a general JSON parser.
     */
    @JvmStatic
    fun field(json: String?, name: String): String? {
        if (json == null) {
            return null
        }
        val pattern = Pattern.compile("\"" + Pattern.quote(name) + "\"\\s*:\\s*\"")
        val matcher = pattern.matcher(json)
        if (!matcher.find()) {
            return null
        }
        val out = StringBuilder()
        var i = matcher.end()
        while (i < json.length) {
            val c = json[i]
            i++
            if (c == '"') {
                return out.toString()
            }
            if (c == '\\' && i < json.length) {
                val esc = json[i]
                i++
                when (esc) {
                    '"' -> out.append('"')
                    '\\' -> out.append('\\')
                    '/' -> out.append('/')
                    'b' -> out.append('\b')
                    'f' -> out.append('\u000C')
                    'n' -> out.append('\n')
                    'r' -> out.append('\r')
                    't' -> out.append('\t')
                    'u' -> {
                        if (i + 4 <= json.length) {
                            val code = json.substring(i, i + 4).toIntOrNull(16)
                            if (code != null) {
                                out.append(code.toChar())
                            }
                            i += 4
                        }
                    }
                    else -> out.append(esc)
                }
            } else {
                out.append(c)
            }
        }
        return null
    }

    private fun booleanField(json: String?, name: String): Boolean =
        json != null && Pattern.compile(
            "\"" + Pattern.quote(name) + "\"\\s*:\\s*true"
        ).matcher(json).find()

    private fun jsonString(value: String): String {
        val out = StringBuilder("\"")
        for (c in value) {
            when (c) {
                '"' -> out.append("\\\"")
                '\\' -> out.append("\\\\")
                '\b' -> out.append("\\b")
                '\u000C' -> out.append("\\f")
                '\n' -> out.append("\\n")
                '\r' -> out.append("\\r")
                '\t' -> out.append("\\t")
                else -> {
                    if (c.code < 0x20) {
                        out.append(String.format("\\u%04x", c.code))
                    } else {
                        out.append(c)
                    }
                }
            }
        }
        return out.append('"').toString()
    }

    // ---- HTTP ---------------------------------------------------------------

    private fun request(url: String): HttpRequest.Builder =
        HttpRequest.newBuilder(URI.create(url))
            .header("User-Agent", USER_AGENT)
            .timeout(Duration.ofSeconds(180))

    private fun send(request: HttpRequest): String {
        val response = client.send(request, HttpResponse.BodyHandlers.ofString())
        val body = response.body() ?: ""
        if (response.statusCode() < 200 || response.statusCode() >= 300) {
            val message = field(body, "message")
            throw StashException(
                if (!message.isNullOrEmpty()) message
                else "stash request failed: " + response.statusCode(),
                response.statusCode()
            )
        }
        return body
    }

    private fun postJson(path: String, json: String): String {
        val request = request(BASE_URL + path)
            .header("Content-Type", "application/json")
            .POST(HttpRequest.BodyPublishers.ofString(json, StandardCharsets.UTF_8))
            .build()
        return send(request)
    }

    private fun postMultipart(
        path: String,
        fields: Map<String, String>,
        fileField: String,
        filename: String,
        content: ByteArray,
        mime: String
    ): String {
        val multipart = buildMultipart(fields, fileField, filename, content, mime)
        val request = request(BASE_URL + path)
            .header("Content-Type", multipart.contentType)
            .POST(HttpRequest.BodyPublishers.ofByteArray(multipart.body))
            .build()
        return send(request)
    }

    private fun buildMultipart(
        fields: Map<String, String>,
        fileField: String,
        filename: String,
        content: ByteArray,
        mime: String
    ): Multipart {
        val raw = ByteArray(16)
        random.nextBytes(raw)
        val boundary = "----stashcc" + HexFormat.of().formatHex(raw)
        val out = ByteArrayOutputStream()
        for ((key, value) in fields) {
            out.writeBytes(
                ("--" + boundary + "\r\n" +
                    "Content-Disposition: form-data; name=\"" + key + "\"\r\n\r\n" +
                    value + "\r\n").toByteArray(StandardCharsets.UTF_8)
            )
        }
        val safeName = filename.replace("\"", "").replace("\r", "").replace("\n", "")
        out.writeBytes(
            ("--" + boundary + "\r\n" +
                "Content-Disposition: form-data; name=\"" + fileField +
                "\"; filename=\"" + safeName + "\"\r\n" +
                "Content-Type: " + mime + "\r\n\r\n").toByteArray(StandardCharsets.UTF_8)
        )
        out.writeBytes(content)
        out.writeBytes(("\r\n--" + boundary + "--\r\n").toByteArray(StandardCharsets.UTF_8))
        return Multipart(out.toByteArray(), "multipart/form-data; boundary=" + boundary)
    }

    // ---- Util ---------------------------------------------------------------

    private fun validateExpiry(expiry: String) {
        require(expiry in EXPIRIES) { "expiry must be 5m|1h|1d|1mo|forever" }
    }

    private fun validateMaxDownloads(maxDownloads: Int?) {
        require(maxDownloads == null || maxDownloads in MAX_DOWNLOADS) {
            "maxDownloads must be 1, 3, 10 or null"
        }
    }

    private fun sha256Hex(data: ByteArray): String =
        HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(data))

    private fun mimeType(path: Path, name: String): String {
        try {
            val probed = Files.probeContentType(path)
            if (probed != null) {
                return probed
            }
        } catch (e: IOException) {
            // lanjut ke tebakan ekstensi / fall through to the extension guess
        }
        val ext = name.substringAfterLast('.', "").lowercase(Locale.ROOT)
        return when (ext) {
            "jpg", "jpeg" -> "image/jpeg"
            "png" -> "image/png"
            "gif" -> "image/gif"
            "webp" -> "image/webp"
            "svg" -> "image/svg+xml"
            "mp4" -> "video/mp4"
            "webm" -> "video/webm"
            "mp3" -> "audio/mpeg"
            "wav" -> "audio/wav"
            "pdf" -> "application/pdf"
            "zip" -> "application/zip"
            "txt", "md", "log" -> "text/plain"
            "json" -> "application/json"
            else -> "application/octet-stream"
        }
    }
}
