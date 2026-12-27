# frozen_string_literal: true

# stashcc — Ruby client for stash.cc.cd / client Ruby untuk stash.cc.cd.
# Standard library only (net/http). Plain uploads only: client-side password
# encryption is JavaScript-SDK only.
# Stdlib saja (net/http). Upload biasa saja: enkripsi password client-side
# hanya ada di SDK JavaScript.

require "digest"
require "json"
require "net/http"
require "securerandom"
require "uri"

module Stashcc
  BASE_URL = "https://stash.cc.cd"
  USER_AGENT = "stashcc-ruby/1.0"
  CHUNK = 2 * 1024 * 1024
  THRESHOLD = 4 * 1024 * 1024
  MAX_SIZE = 50 * 1024 * 1024
  EXPIRIES = %w[5m 1h 1d 1mo forever].freeze
  REASONS = %w[spam malware illegal privacy other].freeze

  # Error returned by the stash server. / Error dari server stash.
  class Error < StandardError
    attr_reader :status

    def initialize(message, status = nil)
      super(message)
      @status = status
    end
  end

  class << self
    # Upload a file (max 50 MB; chunked automatically from 4 MB up).
    # expiry: "5m"|"1h"|"1d"|"1mo"|"forever". max_downloads: 1|3|10 or nil.
    # Returns a Hash with "id", "url", "dl", "delete_token" (keep it, shown
    # only once).
    # Upload file (maks 50 MB; otomatis chunked mulai 4 MB).
    # expiry: "5m"|"1h"|"1d"|"1mo"|"forever". max_downloads: 1|3|10 atau nil.
    # Mengembalikan Hash berisi "id", "url", "dl", "delete_token" (simpan,
    # cuma muncul sekali).
    def upload(path, expiry: "1d", max_downloads: nil)
      validate_expiry(expiry)
      validate_max_downloads(max_downloads)
      data = File.binread(path)
      if data.bytesize > MAX_SIZE
        raise ArgumentError, "file exceeds the 50 MB limit / file melebihi batas 50 MB"
      end

      name = File.basename(path)
      mime = guess_mime(name)
      sha = Digest::SHA256.hexdigest(data)

      # Small file: single-shot multipart. / File kecil: multipart sekali kirim.
      if data.bytesize < THRESHOLD
        fields = { "expiry" => expiry, "sha" => sha }
        fields["maxDownloads"] = max_downloads.to_s if max_downloads
        body, content_type = multipart(fields, "file", name, data, mime)
        return request("/api/upload", body: body, content_type: content_type)
      end

      # Large file: 2 MB chunks, then finish. / File besar: chunk 2 MB, lalu finish.
      upload_id = SecureRandom.hex(16)[0, 22]
      total = (data.bytesize + CHUNK - 1) / CHUNK
      total.times do |i|
        fields = {
          "uploadId" => upload_id,
          "index" => i.to_s,
          "total" => total.to_s
        }
        if i.zero?
          fields["sha"] = sha
          fields["expiry"] = expiry
          fields["maxDownloads"] = max_downloads.to_s if max_downloads
        end
        chunk = data.byteslice(i * CHUNK, CHUNK)
        body, content_type = multipart(
          fields, "chunk", "part-#{i}", chunk, "application/octet-stream"
        )
        res = request("/api/upload/chunk", body: body, content_type: content_type)
        # Server already has this file: done early.
        # Server sudah punya file ini: selesai lebih awal.
        return res if res["dedup"]
      end

      post_json("/api/upload/finish", {
                  "uploadId" => upload_id,
                  "total" => total,
                  "name" => name,
                  "mime" => mime,
                  "size" => data.bytesize,
                  "sha" => sha,
                  "expiry" => expiry,
                  "maxDownloads" => max_downloads,
                  "encrypted" => false,
                  "origMime" => nil,
                  "origName" => nil
                })
    end

    # Download a file by id; also writes it to dest when given.
    # Unduh file berdasarkan id; sekalian ditulis ke dest bila diisi.
    def download(id, dest: nil)
      uri = URI("#{BASE_URL}/f/#{URI.encode_www_form_component(id.to_s)}?raw=1")
      response = nil
      6.times do
        response = http_request(uri, Net::HTTP::Get.new(uri))
        break unless response.is_a?(Net::HTTPRedirection) && response["location"]

        uri = URI.join(uri.to_s, response["location"])
      end
      unless response.is_a?(Net::HTTPSuccess)
        raise Error.new("stash download failed: #{response.code}", response.code.to_i)
      end

      data = response.body.to_s.dup.force_encoding(Encoding::BINARY)
      File.binwrite(dest, data) if dest
      data
    end

    # Delete a file with its delete_token. / Hapus file pakai delete_token.
    def remove(id, token)
      post_json("/api/delete", { "id" => id, "token" => token })
    end

    # Extend a file lifetime ("5m"|"1h"|"1d"|"1mo"|"forever").
    # Perpanjang masa berlaku file ("5m"|"1h"|"1d"|"1mo"|"forever").
    def extend(id, token, expiry)
      validate_expiry(expiry)
      post_json("/api/extend", { "id" => id, "token" => token, "expiry" => expiry })
    end

    # Combine 2-20 files into one album link.
    # Gabungkan 2-20 file jadi satu tautan album.
    def album(ids)
      list = Array(ids)
      unless (2..20).cover?(list.length)
        raise ArgumentError, "album needs 2-20 file ids / album butuh 2-20 id file"
      end

      post_json("/api/album", { "ids" => list })
    end

    # Report a file. reason: "spam"|"malware"|"illegal"|"privacy"|"other".
    # Laporkan file. reason: "spam"|"malware"|"illegal"|"privacy"|"other".
    def report(id, reason, note = "")
      unless REASONS.include?(reason)
        raise ArgumentError, "reason must be spam|malware|illegal|privacy|other"
      end

      post_json("/api/report", { "id" => id, "reason" => reason, "note" => note.to_s })
    end

    # Check service status: {"ok" => bool, "checked_at" => String}.
    # Cek status layanan: {"ok" => bool, "checked_at" => String}.
    def health
      request("/api/health")
    end

    private

    # --- helpers / pembantu ---

    def post_json(path, payload)
      request(path, body: JSON.generate(payload), content_type: "application/json")
    end

    # JSON request; GET when body is nil, POST otherwise.
    # Request JSON; GET bila body nil, selain itu POST.
    def request(path, body: nil, content_type: nil)
      uri = URI(BASE_URL + path)
      req = body.nil? ? Net::HTTP::Get.new(uri) : Net::HTTP::Post.new(uri)
      req.body = body unless body.nil?
      req["Content-Type"] = content_type if content_type
      response = http_request(uri, req)
      raw = response.body.to_s

      unless response.is_a?(Net::HTTPSuccess)
        raise Error.new(error_message(raw, response.code), response.code.to_i)
      end

      raw.empty? ? {} : JSON.parse(raw)
    end

    def http_request(uri, req)
      # A custom User-Agent is required by the server.
      # User-Agent sendiri wajib dari server.
      req["User-Agent"] = USER_AGENT
      Net::HTTP.start(uri.host, uri.port,
                      use_ssl: uri.scheme == "https",
                      open_timeout: 30, read_timeout: 180) do |http|
        http.request(req)
      end
    end

    def error_message(raw, code)
      message = JSON.parse(raw)["message"]
      return message if message.is_a?(String) && !message.empty?

      raw.empty? ? "stash request failed: #{code}" : raw
    rescue JSON::ParserError, TypeError, NoMethodError
      raw.empty? ? "stash request failed: #{code}" : raw
    end

    # Build a multipart/form-data body. / Bangun body multipart/form-data.
    def multipart(fields, file_field, filename, content, mime)
      boundary = "----stashcc#{SecureRandom.hex(16)}"
      body = String.new(encoding: Encoding::BINARY)
      fields.each do |key, value|
        header = "--#{boundary}\r\n" \
                 "Content-Disposition: form-data; name=\"#{key}\"\r\n\r\n" \
                 "#{value}\r\n"
        body << header.b
      end
      header = "--#{boundary}\r\n" \
               "Content-Disposition: form-data; name=\"#{file_field}\"; " \
               "filename=\"#{filename}\"\r\n" \
               "Content-Type: #{mime}\r\n\r\n"
      body << header.b
      body << content
      body << "\r\n--#{boundary}--\r\n"
      [body, "multipart/form-data; boundary=#{boundary}"]
    end

    def validate_expiry(expiry)
      return if EXPIRIES.include?(expiry)

      raise ArgumentError, "expiry must be 5m|1h|1d|1mo|forever"
    end

    def validate_max_downloads(max_downloads)
      return if max_downloads.nil? || [1, 3, 10].include?(max_downloads)

      raise ArgumentError, "max_downloads must be 1, 3, 10 or nil"
    end

    # Small extension map; unknown types fall back to octet-stream.
    # Peta ekstensi kecil; tipe tak dikenal jatuh ke octet-stream.
    def guess_mime(filename)
      case File.extname(filename).downcase
      when ".jpg", ".jpeg" then "image/jpeg"
      when ".png" then "image/png"
      when ".gif" then "image/gif"
      when ".webp" then "image/webp"
      when ".avif" then "image/avif"
      when ".svg" then "image/svg+xml"
      when ".mp4" then "video/mp4"
      when ".webm" then "video/webm"
      when ".mov" then "video/quicktime"
      when ".mp3" then "audio/mpeg"
      when ".wav" then "audio/wav"
      when ".ogg" then "audio/ogg"
      when ".pdf" then "application/pdf"
      when ".zip" then "application/zip"
      when ".txt" then "text/plain"
      when ".md" then "text/markdown"
      when ".json" then "application/json"
      when ".html" then "text/html"
      when ".csv" then "text/csv"
      else "application/octet-stream"
      end
    end
  end
end
