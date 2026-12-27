// stashcc — Swift client for stash.cc.cd / client Swift untuk stash.cc.cd.
//
// No dependencies (Foundation URLSession + CryptoKit SHA-256).
// Tanpa dependency (Foundation URLSession + SHA-256 CryptoKit).
//
// Plain uploads only: client-side password encryption is available in
// the JavaScript SDK only, not here.
// Upload biasa saja: enkripsi password client-side hanya tersedia di
// SDK JavaScript, bukan di sini.

import Foundation
#if canImport(CryptoKit)
import CryptoKit
#endif
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Error returned by the stash server, or an invalid argument /
/// Error dari server stash, atau argumen tidak valid.
public enum StashError: Error, CustomStringConvertible {
    case server(message: String, statusCode: Int)
    case invalidArgument(String)
    case unexpectedResponse

    public var description: String {
        switch self {
        case .server(let message, let statusCode):
            return "StashError (\(statusCode)): \(message)"
        case .invalidArgument(let message):
            return "StashError: \(message)"
        case .unexpectedResponse:
            return "StashError: unexpected response from stash server"
        }
    }
}

/// Client for stash.cc.cd / Client untuk stash.cc.cd.
///
/// All calls are `async` and return the decoded JSON object as
/// `[String: Any]` (upload results contain `id`, `url`, `dl` and
/// `delete_token`).
/// Semua panggilan `async` dan mengembalikan objek JSON ter-decode
/// sebagai `[String: Any]` (hasil upload berisi `id`, `url`, `dl` dan
/// `delete_token`).
public enum Stash {
    /// Base URL of the service / URL dasar layanan.
    public static let baseURL = "https://stash.cc.cd"

    private static let userAgent = "stashcc-swift/1.0"
    private static let chunkSize = 2 * 1024 * 1024 // 2 MB per chunk / per potongan
    private static let threshold = 4 * 1024 * 1024 // chunked at >= 4 MB / >= 4 MB dipotong
    private static let maxSize = 50 * 1024 * 1024 // 50 MB hard limit / batas keras 50 MB
    private static let expiries: Set<String> = ["5m", "1h", "1d", "1mo", "forever"]
    private static let reportReasons: Set<String> = [
        "spam", "malware", "illegal", "privacy", "other",
    ]

    // MARK: - Upload

    /// Uploads the file at `fileURL` / Upload file di `fileURL`.
    ///
    /// - Parameters:
    ///   - expiry: `5m`, `1h`, `1d`, `1mo` or `forever`.
    ///   - maxDownloads: `1`, `3` or `10` (nil = unlimited / tanpa batas).
    ///
    /// Max file size 50 MB; files >= 4 MB are uploaded in 2 MB chunks.
    /// Ukuran file maks 50 MB; file >= 4 MB diupload per potongan 2 MB.
    /// Keep the returned `delete_token`, it is shown only once /
    /// Simpan `delete_token` yang dikembalikan, cuma muncul sekali.
    public static func upload(
        fileURL: URL,
        expiry: String = "1d",
        maxDownloads: Int? = nil
    ) async throws -> [String: Any] {
        let data = try Data(contentsOf: fileURL)
        return try await upload(
            data: data,
            name: fileURL.lastPathComponent,
            expiry: expiry,
            maxDownloads: maxDownloads
        )
    }

    /// Uploads raw `data` under `name` / Upload `data` mentah dengan
    /// nama `name`. Same options and result as `upload(fileURL:)` /
    /// Opsi dan hasil sama seperti `upload(fileURL:)`.
    public static func upload(
        data: Data,
        name: String,
        mime: String? = nil,
        expiry: String = "1d",
        maxDownloads: Int? = nil
    ) async throws -> [String: Any] {
        try validate(expiry: expiry)
        if let maxDownloads, ![1, 3, 10].contains(maxDownloads) {
            throw StashError.invalidArgument("maxDownloads must be 1, 3 or 10")
        }
        if data.count > maxSize {
            throw StashError.invalidArgument("file is larger than the 50 MB limit")
        }
        let contentType = mime ?? guessMime(name: name)
        let sha = sha256Hex(data)

        // Small file: single-shot upload / File kecil: upload sekali kirim.
        if data.count < threshold {
            var fields = ["expiry": expiry, "sha": sha]
            if let maxDownloads { fields["maxDownloads"] = String(maxDownloads) }
            let part = multipart(
                fields: fields, fileField: "file", filename: name,
                content: data, mime: contentType)
            return try await requestJSON(
                method: "POST", path: "/api/upload",
                body: part.body, contentType: part.contentType)
        }

        // Large file: 2 MB chunks, then finish / File besar: potongan
        // 2 MB, lalu finish.
        let uploadId = String(
            UUID().uuidString.replacingOccurrences(of: "-", with: "")
                .lowercased().prefix(22)) // 22 hex chars / 22 karakter hex
        let total = (data.count + chunkSize - 1) / chunkSize
        for i in 0..<total {
            let start = i * chunkSize
            let end = min(start + chunkSize, data.count)
            var fields = [
                "uploadId": uploadId,
                "index": String(i),
                "total": String(total),
            ]
            if i == 0 {
                fields["sha"] = sha
                fields["expiry"] = expiry
                if let maxDownloads {
                    fields["maxDownloads"] = String(maxDownloads)
                }
            }
            let part = multipart(
                fields: fields, fileField: "chunk", filename: "part-\(i)",
                content: data.subdata(in: start..<end),
                mime: "application/octet-stream")
            let res = try await requestJSON(
                method: "POST", path: "/api/upload/chunk",
                body: part.body, contentType: part.contentType)
            // Server already has this file / Server sudah punya file ini.
            if (res["dedup"] as? Bool) == true { return res }
        }
        let payload: [String: Any] = [
            "uploadId": uploadId,
            "total": total,
            "name": name,
            "mime": contentType,
            "size": data.count,
            "sha": sha,
            "expiry": expiry,
            "maxDownloads": maxDownloads.map { $0 as Any } ?? NSNull(),
            "encrypted": false,
            "origMime": NSNull(),
            "origName": NSNull(),
        ]
        return try await postJSON(path: "/api/upload/finish", payload: payload)
    }

    // MARK: - Download / Unduh

    /// Downloads a file by `id` and returns its bytes / Unduh file
    /// berdasarkan `id` dan kembalikan bytes-nya.
    public static func download(id: String) async throws -> Data {
        let escaped = id.addingPercentEncoding(
            withAllowedCharacters: .urlPathAllowed) ?? id
        return try await requestData(
            method: "GET", path: "/f/\(escaped)?raw=1", body: nil, contentType: nil)
    }

    /// Downloads a file by `id` and writes it to `destination` / Unduh
    /// file berdasarkan `id` dan tulis ke `destination`.
    public static func download(id: String, to destination: URL) async throws {
        let data = try await download(id: id)
        try data.write(to: destination)
    }

    // MARK: - Manage / Kelola

    /// Deletes a file using its `delete_token` / Hapus file pakai
    /// `delete_token`-nya.
    public static func remove(id: String, token: String) async throws -> [String: Any] {
        try await postJSON(path: "/api/delete", payload: ["id": id, "token": token])
    }

    /// Extends a file lifetime / Perpanjang masa berlaku file.
    /// `expiry`: `5m`, `1h`, `1d`, `1mo` or `forever`.
    public static func extend(
        id: String, token: String, expiry: String
    ) async throws -> [String: Any] {
        try validate(expiry: expiry)
        return try await postJSON(
            path: "/api/extend",
            payload: ["id": id, "token": token, "expiry": expiry])
    }

    /// Combines 2-20 files into one album link / Gabungkan 2-20 file
    /// jadi satu link album.
    public static func album(ids: [String]) async throws -> [String: Any] {
        if ids.count < 2 || ids.count > 20 {
            throw StashError.invalidArgument("album needs 2-20 file ids")
        }
        return try await postJSON(path: "/api/album", payload: ["ids": ids])
    }

    /// Reports a file / Laporkan file. `reason`: `spam`, `malware`,
    /// `illegal`, `privacy` or `other`.
    public static func report(
        id: String, reason: String, note: String = ""
    ) async throws -> [String: Any] {
        if !reportReasons.contains(reason) {
            throw StashError.invalidArgument(
                "reason must be spam, malware, illegal, privacy or other")
        }
        return try await postJSON(
            path: "/api/report",
            payload: ["id": id, "reason": reason, "note": note])
    }

    /// Checks service status / Cek status layanan.
    /// Returns `["ok": Bool, "checked_at": String]`.
    public static func health() async throws -> [String: Any] {
        try await requestJSON(
            method: "GET", path: "/api/health", body: nil, contentType: nil)
    }

    // MARK: - Helpers / Pembantu

    private static func validate(expiry: String) throws {
        if !expiries.contains(expiry) {
            throw StashError.invalidArgument(
                "expiry must be one of 5m, 1h, 1d, 1mo, forever")
        }
    }

    private static func sha256Hex(_ data: Data) -> String {
        #if canImport(CryptoKit)
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        #else
        return SHA256Pure.hexDigest([UInt8](data))
        #endif
    }

    /// Minimal MIME guess by extension / Tebakan MIME sederhana dari
    /// ekstensi.
    private static func guessMime(name: String) -> String {
        let ext = (name as NSString).pathExtension.lowercased()
        let types: [String: String] = [
            "jpg": "image/jpeg",
            "jpeg": "image/jpeg",
            "png": "image/png",
            "gif": "image/gif",
            "webp": "image/webp",
            "svg": "image/svg+xml",
            "mp4": "video/mp4",
            "webm": "video/webm",
            "mov": "video/quicktime",
            "mp3": "audio/mpeg",
            "wav": "audio/wav",
            "ogg": "audio/ogg",
            "pdf": "application/pdf",
            "txt": "text/plain",
            "md": "text/markdown",
            "json": "application/json",
            "zip": "application/zip",
        ]
        return types[ext] ?? "application/octet-stream"
    }

    private static func safeFilename(_ name: String) -> String {
        name.replacingOccurrences(of: "\"", with: "_")
            .replacingOccurrences(of: "\r", with: "_")
            .replacingOccurrences(of: "\n", with: "_")
    }

    /// Builds a multipart/form-data body / Membangun body
    /// multipart/form-data.
    private static func multipart(
        fields: [String: String],
        fileField: String,
        filename: String,
        content: Data,
        mime: String
    ) -> (body: Data, contentType: String) {
        let boundary = "----stashcc\(UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased())"
        var body = Data()
        for (key, value) in fields {
            body.append(Data(
                "--\(boundary)\r\nContent-Disposition: form-data; name=\"\(key)\"\r\n\r\n\(value)\r\n".utf8))
        }
        body.append(Data(
            "--\(boundary)\r\nContent-Disposition: form-data; name=\"\(fileField)\"; filename=\"\(safeFilename(filename))\"\r\nContent-Type: \(mime)\r\n\r\n".utf8))
        body.append(content)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        return (body, "multipart/form-data; boundary=\(boundary)")
    }

    private static func postJSON(
        path: String, payload: [String: Any]
    ) async throws -> [String: Any] {
        let body = try JSONSerialization.data(withJSONObject: payload)
        return try await requestJSON(
            method: "POST", path: path, body: body,
            contentType: "application/json")
    }

    /// Sends a request and decodes the JSON object response / Mengirim
    /// request dan men-decode respons objek JSON.
    private static func requestJSON(
        method: String, path: String, body: Data?, contentType: String?
    ) async throws -> [String: Any] {
        let data = try await requestData(
            method: method, path: path, body: body, contentType: contentType)
        if data.isEmpty { return [:] }
        guard
            let object = try? JSONSerialization.jsonObject(with: data),
            let dict = object as? [String: Any]
        else {
            throw StashError.unexpectedResponse
        }
        return dict
    }

    /// Sends one request and returns the raw body, throwing
    /// `StashError.server` on HTTP >= 400 / Mengirim satu request dan
    /// mengembalikan body mentah, melempar `StashError.server` pada
    /// HTTP >= 400.
    private static func requestData(
        method: String, path: String, body: Data?, contentType: String?
    ) async throws -> Data {
        guard let url = URL(string: baseURL + path) else {
            throw StashError.invalidArgument("invalid path: \(path)")
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        // A custom User-Agent is required by the API /
        // User-Agent sendiri wajib menurut API.
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        if let contentType {
            request.setValue(contentType, forHTTPHeaderField: "Content-Type")
        }
        request.httpBody = body
        request.timeoutInterval = 120

        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status >= 400 {
            var message = "stash request failed: \(status)"
            if let object = try? JSONSerialization.jsonObject(with: data),
                let dict = object as? [String: Any]
            {
                if let text = dict["message"] as? String {
                    message = text
                } else if let text = dict["error"] as? String {
                    message = text
                }
            }
            throw StashError.server(message: message, statusCode: status)
        }
        return data
    }
}

#if !canImport(CryptoKit)
/// SHA-256 murni Swift untuk Linux (CryptoKit tidak ada di sana).
/// Pure-Swift SHA-256 for Linux (no CryptoKit there).
enum SHA256Pure {
    private static let k: [UInt32] = [
        0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
        0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
        0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
        0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
        0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
        0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
        0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
        0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
    ]

    static func hexDigest(_ message: [UInt8]) -> String {
        var h: [UInt32] = [0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
                           0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19]
        var msg = message
        let bitLen = UInt64(message.count) * 8
        msg.append(0x80)
        while msg.count % 64 != 56 { msg.append(0) }
        for i in (0..<8).reversed() { msg.append(UInt8((bitLen >> UInt64(i * 8)) & 0xff)) }

        func rotr(_ x: UInt32, _ n: UInt32) -> UInt32 { (x >> n) | (x << (32 - n)) }

        for chunkStart in stride(from: 0, to: msg.count, by: 64) {
            var w = [UInt32](repeating: 0, count: 64)
            for i in 0..<16 {
                let j = chunkStart + i * 4
                w[i] = UInt32(msg[j]) << 24 | UInt32(msg[j + 1]) << 16
                    | UInt32(msg[j + 2]) << 8 | UInt32(msg[j + 3])
            }
            for i in 16..<64 {
                let s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >> 3)
                let s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >> 10)
                w[i] = w[i - 16] &+ s0 &+ w[i - 7] &+ s1
            }
            var (a, b, c, d, e, f, g, hh) = (h[0], h[1], h[2], h[3], h[4], h[5], h[6], h[7])
            for i in 0..<64 {
                let s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25)
                let ch = (e & f) ^ (~e & g)
                let t1 = hh &+ s1 &+ ch &+ k[i] &+ w[i]
                let s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22)
                let maj = (a & b) ^ (a & c) ^ (b & c)
                let t2 = s0 &+ maj
                hh = g; g = f; f = e; e = d &+ t1
                d = c; c = b; b = a; a = t1 &+ t2
            }
            h = [h[0] &+ a, h[1] &+ b, h[2] &+ c, h[3] &+ d,
                 h[4] &+ e, h[5] &+ f, h[6] &+ g, h[7] &+ hh]
        }
        return h.map { String(format: "%08x", $0) }.joined()
    }
}
#endif
