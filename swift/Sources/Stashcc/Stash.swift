// stashcc — Swift client for stash.cc.cd / client Swift untuk stash.cc.cd.
//
// No dependencies (Foundation URLSession + CryptoKit SHA-256).
// Tanpa dependency (Foundation URLSession + SHA-256 CryptoKit).
//
// Plain uploads only: client-side password encryption is available in
// the JavaScript SDK only, not here.
// Upload biasa saja: enkripsi password client-side hanya tersedia di
// SDK JavaScript, bukan di sini.

import CryptoKit
import Foundation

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
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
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
