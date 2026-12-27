// stashcc — C++ client for stash.cc.cd / klien C++ untuk stash.cc.cd.
//
// Header-only, C++17. The only dependency is libcurl (>= 7.56 for the
// curl_mime API). Plain uploads only: client-side password encryption is
// available in the JavaScript SDK only, not here.
// Header-only, C++17. Satu-satunya dependency adalah libcurl (>= 7.56 untuk
// API curl_mime). Upload biasa saja: enkripsi password client-side hanya ada
// di SDK JavaScript, bukan di sini.
//
// Every function returns the raw JSON response body as std::string
// (download() returns the raw file bytes) and throws stashcc::Error on
// HTTP or transport failure, std::invalid_argument on bad arguments.
// Semua fungsi mengembalikan body JSON mentah sebagai std::string
// (download() mengembalikan bytes file mentah) dan melempar stashcc::Error
// bila HTTP/transport gagal, std::invalid_argument bila argumen salah.
//
// License: MIT © 2026 elkhaff. Support: https://penggemar.id/elkaff_void/donate

#ifndef STASHCC_STASH_HPP
#define STASHCC_STASH_HPP

#include <algorithm>
#include <array>
#include <cstdint>
#include <cstring>
#include <fstream>
#include <memory>
#include <mutex>
#include <random>
#include <stdexcept>
#include <string>
#include <utility>
#include <vector>

#include <curl/curl.h>

namespace stashcc {

// Base URL and User-Agent sent on every request.
// Base URL dan User-Agent yang dikirim di setiap request.
inline constexpr const char* kBaseUrl = "https://stash.cc.cd";
inline constexpr const char* kUserAgent = "stashcc-cpp/1.0";

// Error from the stash server or the transport layer.
// Error dari server stash atau lapisan transport.
class Error : public std::runtime_error {
public:
    Error(const std::string& message, long status = 0)
        : std::runtime_error(message), status_(status) {}
    // HTTP status code, or 0 for transport errors.
    // Kode status HTTP, atau 0 untuk error transport.
    long status() const noexcept { return status_; }

private:
    long status_;
};

namespace detail {

inline constexpr std::size_t kChunkSize = 2 * 1024 * 1024;
inline constexpr std::size_t kChunkThreshold = 4 * 1024 * 1024;
inline constexpr std::size_t kMaxFileSize = 50 * 1024 * 1024;

// --- SHA-256 (compact pure implementation, no OpenSSL needed) ---
// --- SHA-256 (implementasi murni ringkas, tanpa OpenSSL) ---
inline std::string sha256_hex(const std::string& data) {
    static constexpr std::uint32_t k[64] = {
        0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1,
        0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
        0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
        0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
        0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
        0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
        0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
        0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
        0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
        0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
        0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2};
    std::uint32_t h[8] = {0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
                          0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19};
    auto rotr = [](std::uint32_t x, int n) { return (x >> n) | (x << (32 - n)); };

    std::string msg = data;
    const std::uint64_t bit_len = static_cast<std::uint64_t>(data.size()) * 8;
    msg.push_back(static_cast<char>(0x80));
    while (msg.size() % 64 != 56) msg.push_back('\0');
    for (int i = 7; i >= 0; --i)
        msg.push_back(static_cast<char>((bit_len >> (i * 8)) & 0xff));

    for (std::size_t off = 0; off < msg.size(); off += 64) {
        std::uint32_t w[64];
        for (int i = 0; i < 16; ++i) {
            const auto* p = reinterpret_cast<const unsigned char*>(msg.data() + off + i * 4);
            w[i] = (std::uint32_t(p[0]) << 24) | (std::uint32_t(p[1]) << 16) |
                   (std::uint32_t(p[2]) << 8) | std::uint32_t(p[3]);
        }
        for (int i = 16; i < 64; ++i) {
            const std::uint32_t s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >> 3);
            const std::uint32_t s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >> 10);
            w[i] = w[i - 16] + s0 + w[i - 7] + s1;
        }
        std::uint32_t a = h[0], b = h[1], c = h[2], d = h[3];
        std::uint32_t e = h[4], f = h[5], g = h[6], hh = h[7];
        for (int i = 0; i < 64; ++i) {
            const std::uint32_t s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
            const std::uint32_t ch = (e & f) ^ (~e & g);
            const std::uint32_t t1 = hh + s1 + ch + k[i] + w[i];
            const std::uint32_t s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
            const std::uint32_t maj = (a & b) ^ (a & c) ^ (b & c);
            const std::uint32_t t2 = s0 + maj;
            hh = g; g = f; f = e; e = d + t1;
            d = c; c = b; b = a; a = t1 + t2;
        }
        h[0] += a; h[1] += b; h[2] += c; h[3] += d;
        h[4] += e; h[5] += f; h[6] += g; h[7] += hh;
    }

    static constexpr char hex[] = "0123456789abcdef";
    std::string out;
    out.reserve(64);
    for (std::uint32_t v : h)
        for (int i = 7; i >= 0; --i) out.push_back(hex[(v >> (i * 4)) & 0xf]);
    return out;
}

// Escape a string for embedding in JSON / escape string untuk JSON.
inline std::string json_escape(const std::string& s) {
    std::string out;
    out.reserve(s.size() + 2);
    for (unsigned char c : s) {
        switch (c) {
            case '"': out += "\\\""; break;
            case '\\': out += "\\\\"; break;
            case '\n': out += "\\n"; break;
            case '\r': out += "\\r"; break;
            case '\t': out += "\\t"; break;
            default:
                if (c < 0x20) {
                    static constexpr char hex[] = "0123456789abcdef";
                    out += "\\u00";
                    out.push_back(hex[c >> 4]);
                    out.push_back(hex[c & 0xf]);
                } else {
                    out.push_back(static_cast<char>(c));
                }
        }
    }
    return out;
}

inline std::string json_string(const std::string& s) {
    return "\"" + json_escape(s) + "\"";
}

// Crude check for `"key":true` in a JSON body (used for dedup).
// Cek sederhana `"key":true` di body JSON (untuk dedup).
inline bool json_bool_true(const std::string& body, const std::string& key) {
    const std::string needle = "\"" + key + "\"";
    std::size_t pos = body.find(needle);
    if (pos == std::string::npos) return false;
    pos = body.find(':', pos + needle.size());
    if (pos == std::string::npos) return false;
    ++pos;
    while (pos < body.size() && (body[pos] == ' ' || body[pos] == '\t')) ++pos;
    return body.compare(pos, 4, "true") == 0;
}

inline void ensure_curl_init() {
    static std::once_flag flag;
    std::call_once(flag, [] { curl_global_init(CURL_GLOBAL_DEFAULT); });
}

struct CurlDeleter { void operator()(CURL* p) const { curl_easy_cleanup(p); } };
struct MimeDeleter { void operator()(curl_mime* p) const { curl_mime_free(p); } };
struct SlistDeleter { void operator()(curl_slist* p) const { curl_slist_free_all(p); } };

inline std::size_t write_cb(char* ptr, std::size_t size, std::size_t nmemb, void* userdata) {
    auto* out = static_cast<std::string*>(userdata);
    out->append(ptr, size * nmemb);
    return size * nmemb;
}

// Perform one request; returns the body, throws Error on failure.
// Jalankan satu request; kembalikan body, lempar Error bila gagal.
inline std::string perform(CURL* curl) {
    std::string body;
    curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, &write_cb);
    curl_easy_setopt(curl, CURLOPT_WRITEDATA, &body);
    curl_easy_setopt(curl, CURLOPT_USERAGENT, kUserAgent);
    curl_easy_setopt(curl, CURLOPT_FOLLOWLOCATION, 1L);
    curl_easy_setopt(curl, CURLOPT_TIMEOUT, 120L);
    const CURLcode rc = curl_easy_perform(curl);
    if (rc != CURLE_OK)
        throw Error(std::string("stash request failed: ") + curl_easy_strerror(rc));
    long status = 0;
    curl_easy_getinfo(curl, CURLINFO_RESPONSE_CODE, &status);
    if (status >= 400)
        throw Error(body.empty() ? "stash request failed: " + std::to_string(status) : body,
                    status);
    return body;
}

inline std::unique_ptr<CURL, CurlDeleter> make_curl(const std::string& path) {
    ensure_curl_init();
    std::unique_ptr<CURL, CurlDeleter> curl(curl_easy_init());
    if (!curl) throw Error("curl_easy_init failed");
    const std::string url = std::string(kBaseUrl) + path;
    curl_easy_setopt(curl.get(), CURLOPT_URL, url.c_str());
    return curl;
}

// POST a JSON body / POST body JSON.
inline std::string post_json(const std::string& path, const std::string& json) {
    auto curl = make_curl(path);
    std::unique_ptr<curl_slist, SlistDeleter> headers(
        curl_slist_append(nullptr, "Content-Type: application/json"));
    curl_easy_setopt(curl.get(), CURLOPT_HTTPHEADER, headers.get());
    curl_easy_setopt(curl.get(), CURLOPT_POST, 1L);
    curl_easy_setopt(curl.get(), CURLOPT_POSTFIELDS, json.c_str());
    curl_easy_setopt(curl.get(), CURLOPT_POSTFIELDSIZE, static_cast<long>(json.size()));
    return perform(curl.get());
}

// POST multipart: text fields plus one file part (binary-safe).
// POST multipart: field teks plus satu part file (aman untuk binary).
inline std::string post_multipart(
    const std::string& path,
    const std::vector<std::pair<std::string, std::string>>& fields,
    const std::string& file_field, const std::string& filename,
    const char* data, std::size_t size, const std::string& mime) {
    auto curl = make_curl(path);
    std::unique_ptr<curl_mime, MimeDeleter> form(curl_mime_init(curl.get()));
    if (!form) throw Error("curl_mime_init failed");
    for (const auto& field : fields) {
        curl_mimepart* part = curl_mime_addpart(form.get());
        curl_mime_name(part, field.first.c_str());
        curl_mime_data(part, field.second.c_str(), CURL_ZERO_TERMINATED);
    }
    // Strip characters that would break the Content-Disposition header.
    // Buang karakter yang bisa merusak header Content-Disposition.
    std::string safe_name = filename;
    for (char& c : safe_name)
        if (c == '"' || c == '\r' || c == '\n') c = '_';
    curl_mimepart* part = curl_mime_addpart(form.get());
    curl_mime_name(part, file_field.c_str());
    curl_mime_filename(part, safe_name.c_str());
    curl_mime_type(part, mime.c_str());
    curl_mime_data(part, data, size);
    curl_easy_setopt(curl.get(), CURLOPT_MIMEPOST, form.get());
    return perform(curl.get());
}

inline std::string guess_mime(const std::string& name) {
    const std::size_t dot = name.rfind('.');
    if (dot == std::string::npos) return "application/octet-stream";
    std::string ext = name.substr(dot + 1);
    for (char& c : ext)
        if (c >= 'A' && c <= 'Z') c = static_cast<char>(c - 'A' + 'a');
    static const std::pair<const char*, const char*> types[] = {
        {"jpg", "image/jpeg"}, {"jpeg", "image/jpeg"}, {"png", "image/png"},
        {"gif", "image/gif"}, {"webp", "image/webp"}, {"svg", "image/svg+xml"},
        {"mp4", "video/mp4"}, {"webm", "video/webm"}, {"mov", "video/quicktime"},
        {"mp3", "audio/mpeg"}, {"wav", "audio/wav"}, {"ogg", "audio/ogg"},
        {"pdf", "application/pdf"}, {"txt", "text/plain"}, {"md", "text/markdown"},
        {"json", "application/json"}, {"zip", "application/zip"},
    };
    for (const auto& t : types)
        if (ext == t.first) return t.second;
    return "application/octet-stream";
}

inline void validate_expiry(const std::string& expiry) {
    if (expiry != "5m" && expiry != "1h" && expiry != "1d" && expiry != "1mo" &&
        expiry != "forever")
        throw std::invalid_argument("expiry must be 5m|1h|1d|1mo|forever");
}

inline void validate_max_downloads(int max_downloads) {
    if (max_downloads != 0 && max_downloads != 1 && max_downloads != 3 &&
        max_downloads != 10)
        throw std::invalid_argument("max_downloads must be 0 (unlimited), 1, 3 or 10");
}

// Random 22-char hex upload id / id upload acak 22 karakter hex.
inline std::string random_upload_id() {
    static constexpr char hex[] = "0123456789abcdef";
    std::random_device rd;
    std::string out;
    out.reserve(22);
    for (int i = 0; i < 22; ++i) out.push_back(hex[rd() & 0xf]);
    return out;
}

}  // namespace detail

// Upload in-memory bytes under the given file name.
// Upload bytes dari memori dengan nama file yang diberikan.
// expiry: "5m"|"1h"|"1d"|"1mo"|"forever"; max_downloads: 0 = unlimited,
// or 1|3|10. Max 50 MB; files >= 4 MB are sent in 2 MB chunks.
// Returns raw JSON with id, url, dl, delete_token (keep it, shown once).
// Mengembalikan JSON mentah berisi id, url, dl, delete_token (simpan,
// hanya muncul sekali).
inline std::string upload_bytes(const std::string& name, const std::string& data,
                                const std::string& expiry = "1d",
                                int max_downloads = 0) {
    detail::validate_expiry(expiry);
    detail::validate_max_downloads(max_downloads);
    if (data.size() > detail::kMaxFileSize)
        throw std::invalid_argument("file exceeds the 50 MB limit");
    const std::string mime = detail::guess_mime(name);
    const std::string sha = detail::sha256_hex(data);

    if (data.size() < detail::kChunkThreshold) {
        std::vector<std::pair<std::string, std::string>> fields = {
            {"expiry", expiry}, {"sha", sha}};
        if (max_downloads) fields.emplace_back("maxDownloads", std::to_string(max_downloads));
        return detail::post_multipart("/api/upload", fields, "file", name, data.data(),
                                      data.size(), mime);
    }

    const std::string upload_id = detail::random_upload_id();
    const std::size_t total =
        (data.size() + detail::kChunkSize - 1) / detail::kChunkSize;
    for (std::size_t i = 0; i < total; ++i) {
        std::vector<std::pair<std::string, std::string>> fields = {
            {"uploadId", upload_id},
            {"index", std::to_string(i)},
            {"total", std::to_string(total)}};
        if (i == 0) {
            fields.emplace_back("sha", sha);
            fields.emplace_back("expiry", expiry);
            if (max_downloads)
                fields.emplace_back("maxDownloads", std::to_string(max_downloads));
        }
        const std::size_t offset = i * detail::kChunkSize;
        const std::size_t length = std::min(detail::kChunkSize, data.size() - offset);
        const std::string res = detail::post_multipart(
            "/api/upload/chunk", fields, "chunk", "part-" + std::to_string(i),
            data.data() + offset, length, "application/octet-stream");
        // Already on the server: it returns the finished result directly.
        // Sudah ada di server: hasil akhirnya langsung dikembalikan.
        if (detail::json_bool_true(res, "dedup")) return res;
    }

    const std::string json =
        "{\"uploadId\":" + detail::json_string(upload_id) +
        ",\"total\":" + std::to_string(total) +
        ",\"name\":" + detail::json_string(name) +
        ",\"mime\":" + detail::json_string(mime) +
        ",\"size\":" + std::to_string(data.size()) +
        ",\"sha\":" + detail::json_string(sha) +
        ",\"expiry\":" + detail::json_string(expiry) +
        ",\"maxDownloads\":" +
        (max_downloads ? std::to_string(max_downloads) : std::string("null")) +
        ",\"encrypted\":false,\"origMime\":null,\"origName\":null}";
    return detail::post_json("/api/upload/finish", json);
}

// Upload a file from disk / Upload file dari disk.
inline std::string upload(const std::string& path, const std::string& expiry = "1d",
                          int max_downloads = 0) {
    std::ifstream in(path, std::ios::binary);
    if (!in) throw Error("cannot open file: " + path);
    const std::string data((std::istreambuf_iterator<char>(in)),
                           std::istreambuf_iterator<char>());
    const std::size_t slash = path.find_last_of("/\\");
    const std::string name = slash == std::string::npos ? path : path.substr(slash + 1);
    return upload_bytes(name, data, expiry, max_downloads);
}

// Download a file; returns the raw bytes / Unduh file; kembalikan bytes mentah.
inline std::string download(const std::string& id) {
    // Percent-encode anything outside the unreserved set.
    // Percent-encode semua di luar karakter unreserved.
    static constexpr char hex[] = "0123456789ABCDEF";
    std::string encoded;
    for (unsigned char c : id) {
        const bool unreserved = (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') ||
                                (c >= '0' && c <= '9') || c == '-' || c == '_' ||
                                c == '.' || c == '~';
        if (unreserved) {
            encoded.push_back(static_cast<char>(c));
        } else {
            encoded.push_back('%');
            encoded.push_back(hex[c >> 4]);
            encoded.push_back(hex[c & 0xf]);
        }
    }
    auto curl = detail::make_curl("/f/" + encoded + "?raw=1");
    return detail::perform(curl.get());
}

// Delete a file with its delete_token / Hapus file pakai delete_token.
inline std::string remove(const std::string& id, const std::string& token) {
    return detail::post_json("/api/delete", "{\"id\":" + detail::json_string(id) +
                                               ",\"token\":" +
                                               detail::json_string(token) + "}");
}

// Extend a file lifetime / Perpanjang masa berlaku file.
// expiry: "5m"|"1h"|"1d"|"1mo"|"forever".
inline std::string extend(const std::string& id, const std::string& token,
                          const std::string& expiry) {
    detail::validate_expiry(expiry);
    return detail::post_json("/api/extend", "{\"id\":" + detail::json_string(id) +
                                               ",\"token\":" + detail::json_string(token) +
                                               ",\"expiry\":" +
                                               detail::json_string(expiry) + "}");
}

// Combine 2-20 files into an album link.
// Gabungkan 2-20 file jadi satu link album.
inline std::string album(const std::vector<std::string>& ids) {
    if (ids.size() < 2 || ids.size() > 20)
        throw std::invalid_argument("album needs 2-20 file ids");
    std::string json = "{\"ids\":[";
    for (std::size_t i = 0; i < ids.size(); ++i) {
        if (i) json += ",";
        json += detail::json_string(ids[i]);
    }
    json += "]}";
    return detail::post_json("/api/album", json);
}

// Report a file / Laporkan file.
// reason: "spam"|"malware"|"illegal"|"privacy"|"other".
inline std::string report(const std::string& id, const std::string& reason,
                          const std::string& note = "") {
    if (reason != "spam" && reason != "malware" && reason != "illegal" &&
        reason != "privacy" && reason != "other")
        throw std::invalid_argument("reason must be spam|malware|illegal|privacy|other");
    return detail::post_json("/api/report", "{\"id\":" + detail::json_string(id) +
                                               ",\"reason\":" +
                                               detail::json_string(reason) +
                                               ",\"note\":" + detail::json_string(note) +
                                               "}");
}

// Check service status / Cek status layanan.
// Returns raw JSON: {"ok": bool, "checked_at": string}.
inline std::string health() {
    auto curl = detail::make_curl("/api/health");
    return detail::perform(curl.get());
}

}  // namespace stashcc

#endif  // STASHCC_STASH_HPP
