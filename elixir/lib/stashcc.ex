defmodule Stashcc do
  @moduledoc """
  Elixir client for [stash.cc.cd](https://stash.cc.cd) — free anonymous
  file sharing, no signup, up to 50 MB per file.

  Zero Hex dependencies: HTTP uses `:httpc` (OTP `inets`/`ssl`), hashing
  uses `:crypto`, and JSON uses the built-in `:json` module from OTP 27.
  On older OTP versions requests still work (a small built-in encoder is
  used) but responses are returned as raw JSON strings instead of maps —
  upgrade to OTP 27 for decoded maps.

  Plain uploads only: client-side password encryption is available in the
  JavaScript SDK only, not here.

  Every function returns `{:ok, result}` or `{:error, reason}`. HTTP
  failures come back as `{:error, {:http, status, body}}`.

  Klien Elixir untuk stash.cc.cd. Tanpa dependency Hex: HTTP memakai
  `:httpc` (inets/ssl bawaan OTP), hashing `:crypto`, JSON memakai modul
  `:json` bawaan OTP 27. Di OTP lebih lama request tetap jalan (encoder
  kecil bawaan) tetapi respons dikembalikan sebagai string JSON mentah,
  bukan map. Upload biasa saja: enkripsi password client-side hanya ada
  di SDK JavaScript. Semua fungsi mengembalikan `{:ok, hasil}` atau
  `{:error, alasan}`; kegagalan HTTP berbentuk
  `{:error, {:http, status, body}}`.

  License: MIT © 2026 elkhaff.
  Support: https://penggemar.id/elkaff_void/donate
  """

  @base_url "https://stash.cc.cd"
  @user_agent ~c"stashcc-elixir/1.0"
  @chunk_size 2 * 1024 * 1024
  @chunk_threshold 4 * 1024 * 1024
  @max_file_size 50 * 1024 * 1024
  @expiries ~w(5m 1h 1d 1mo forever)
  @reasons ~w(spam malware illegal privacy other)

  @type result :: {:ok, map() | binary()} | {:error, term()}

  @doc """
  Upload a file. Options: `:expiry` (`"5m" | "1h" | "1d" | "1mo" |
  "forever"`, default `"1d"`) and `:max_downloads` (`1 | 3 | 10`,
  default unlimited). Max 50 MB; files >= 4 MB are sent in 2 MB chunks.
  Returns `{:ok, %{"id" => _, "url" => _, "dl" => _, "delete_token" => _}}`
  — keep the delete token, it is shown only once.

  Upload file. Opsi `:expiry` dan `:max_downloads` seperti di atas.
  Maks 50 MB; file >= 4 MB dikirim per chunk 2 MB. Simpan
  `delete_token`, hanya muncul sekali.
  """
  @spec upload(Path.t(), keyword()) :: result()
  def upload(path, opts \\ []) do
    expiry = Keyword.get(opts, :expiry, "1d")
    max_downloads = Keyword.get(opts, :max_downloads)

    with :ok <- validate_expiry(expiry),
         :ok <- validate_max_downloads(max_downloads),
         {:ok, data} <- File.read(path) do
      upload_bytes(Path.basename(path), data, expiry, max_downloads)
    end
  end

  @doc """
  Download a file by id; returns `{:ok, bytes}`.
  Unduh file berdasarkan id; mengembalikan `{:ok, bytes}`.
  """
  @spec download(String.t()) :: {:ok, binary()} | {:error, term()}
  def download(id) do
    encoded = URI.encode(id, &URI.char_unreserved?/1)
    request(:get, "/f/#{encoded}?raw=1")
  end

  @doc """
  Delete a file with its delete token.
  Hapus file pakai delete token-nya.
  """
  @spec remove(String.t(), String.t()) :: result()
  def remove(id, token), do: post_json("/api/delete", %{"id" => id, "token" => token})

  @doc """
  Extend a file lifetime (`"5m" | "1h" | "1d" | "1mo" | "forever"`).
  Perpanjang masa berlaku file.
  """
  @spec extend(String.t(), String.t(), String.t()) :: result()
  def extend(id, token, expiry) do
    with :ok <- validate_expiry(expiry) do
      post_json("/api/extend", %{"id" => id, "token" => token, "expiry" => expiry})
    end
  end

  @doc """
  Combine 2-20 files into an album link.
  Gabungkan 2-20 file jadi satu link album.
  """
  @spec album([String.t()]) :: result()
  def album(ids) when is_list(ids) do
    if length(ids) in 2..20 do
      post_json("/api/album", %{"ids" => ids})
    else
      {:error, :album_needs_2_to_20_ids}
    end
  end

  @doc """
  Report a file. Reason: `"spam" | "malware" | "illegal" | "privacy" | "other"`.
  Laporkan file dengan alasan di atas.
  """
  @spec report(String.t(), String.t(), String.t()) :: result()
  def report(id, reason, note \\ "") do
    if reason in @reasons do
      post_json("/api/report", %{"id" => id, "reason" => reason, "note" => note})
    else
      {:error, :invalid_reason}
    end
  end

  @doc """
  Check service status: `{:ok, %{"ok" => boolean, "checked_at" => string}}`.
  Cek status layanan.
  """
  @spec health() :: result()
  def health do
    with {:ok, body} <- request(:get, "/api/health"), do: {:ok, decode_json(body)}
  end

  # --- upload internals / internal upload ---

  defp upload_bytes(_name, data, _expiry, _max_downloads)
       when byte_size(data) > @max_file_size,
       do: {:error, :file_too_large}

  defp upload_bytes(name, data, expiry, max_downloads) do
    sha = :crypto.hash(:sha256, data) |> Base.encode16(case: :lower)
    mime = guess_mime(name)

    if byte_size(data) < @chunk_threshold do
      fields =
        [{"expiry", expiry}, {"sha", sha}] ++
          max_downloads_field(max_downloads)

      post_multipart("/api/upload", fields, "file", name, data, mime)
    else
      upload_chunked(name, data, mime, sha, expiry, max_downloads)
    end
  end

  defp upload_chunked(name, data, mime, sha, expiry, max_downloads) do
    upload_id = :crypto.strong_rand_bytes(11) |> Base.encode16(case: :lower)
    total = div(byte_size(data) + @chunk_size - 1, @chunk_size)
    chunks = for i <- 0..(total - 1), do: {i, binary_part(data, i * @chunk_size, chunk_len(data, i))}

    result =
      Enum.reduce_while(chunks, :ok, fn {i, chunk}, :ok ->
        fields =
          [
            {"uploadId", upload_id},
            {"index", Integer.to_string(i)},
            {"total", Integer.to_string(total)}
          ] ++
            if i == 0 do
              [{"sha", sha}, {"expiry", expiry}] ++ max_downloads_field(max_downloads)
            else
              []
            end

        case post_multipart(
               "/api/upload/chunk",
               fields,
               "chunk",
               "part-#{i}",
               chunk,
               "application/octet-stream"
             ) do
          # Already on the server: it returns the finished result directly.
          # Sudah ada di server: hasil akhirnya langsung dikembalikan.
          {:ok, res} -> if dedup?(res), do: {:halt, {:ok, res}}, else: {:cont, :ok}
          {:error, _} = error -> {:halt, error}
        end
      end)

    case result do
      :ok ->
        post_json("/api/upload/finish", %{
          "uploadId" => upload_id,
          "total" => total,
          "name" => name,
          "mime" => mime,
          "size" => byte_size(data),
          "sha" => sha,
          "expiry" => expiry,
          # :null is how OTP :json spells JSON null (nil would encode as "nil").
          # :null adalah cara :json OTP menulis null JSON.
          "maxDownloads" => max_downloads || :null,
          "encrypted" => false,
          "origMime" => :null,
          "origName" => :null
        })

      other ->
        other
    end
  end

  defp chunk_len(data, i), do: min(@chunk_size, byte_size(data) - i * @chunk_size)

  defp max_downloads_field(nil), do: []
  defp max_downloads_field(n), do: [{"maxDownloads", Integer.to_string(n)}]

  defp dedup?(%{"dedup" => true}), do: true
  defp dedup?(body) when is_binary(body), do: String.contains?(body, ~s("dedup":true)) or String.contains?(body, ~s("dedup": true))
  defp dedup?(_), do: false

  # --- validation / validasi ---

  defp validate_expiry(expiry) when expiry in @expiries, do: :ok
  defp validate_expiry(_), do: {:error, :invalid_expiry}

  defp validate_max_downloads(nil), do: :ok
  defp validate_max_downloads(n) when n in [1, 3, 10], do: :ok
  defp validate_max_downloads(_), do: {:error, :invalid_max_downloads}

  defp guess_mime(name) do
    case name |> Path.extname() |> String.downcase() do
      ext when ext in [".jpg", ".jpeg"] -> "image/jpeg"
      ".png" -> "image/png"
      ".gif" -> "image/gif"
      ".webp" -> "image/webp"
      ".svg" -> "image/svg+xml"
      ".mp4" -> "video/mp4"
      ".webm" -> "video/webm"
      ".mov" -> "video/quicktime"
      ".mp3" -> "audio/mpeg"
      ".wav" -> "audio/wav"
      ".ogg" -> "audio/ogg"
      ".pdf" -> "application/pdf"
      ".txt" -> "text/plain"
      ".md" -> "text/markdown"
      ".json" -> "application/json"
      ".zip" -> "application/zip"
      _ -> "application/octet-stream"
    end
  end

  # --- HTTP via :httpc / HTTP lewat :httpc ---

  defp post_json(path, payload) do
    with {:ok, body} <- request(:post, path, ~c"application/json", encode_json(payload)) do
      {:ok, decode_json(body)}
    end
  end

  defp post_multipart(path, fields, file_field, filename, data, mime) do
    boundary = "----stashcc" <> Base.encode16(:crypto.strong_rand_bytes(12), case: :lower)
    # Strip characters that would break the Content-Disposition header.
    # Buang karakter yang bisa merusak header Content-Disposition.
    safe_name = String.replace(filename, ["\"", "\r", "\n"], "_")

    field_parts =
      Enum.map(fields, fn {k, v} ->
        "--#{boundary}\r\nContent-Disposition: form-data; name=\"#{k}\"\r\n\r\n#{v}\r\n"
      end)

    body =
      IO.iodata_to_binary([
        field_parts,
        "--#{boundary}\r\nContent-Disposition: form-data; name=\"#{file_field}\"; " <>
          "filename=\"#{safe_name}\"\r\nContent-Type: #{mime}\r\n\r\n",
        data,
        "\r\n--#{boundary}--\r\n"
      ])

    content_type = String.to_charlist("multipart/form-data; boundary=#{boundary}")

    with {:ok, resp} <- request(:post, path, content_type, body) do
      {:ok, decode_json(resp)}
    end
  end

  defp request(method, path), do: do_request(method, {@base_url <> path, headers()})

  defp request(:post, path, content_type, body) do
    do_request(:post, {@base_url <> path, headers(), content_type, body})
  end

  defp headers, do: [{~c"user-agent", @user_agent}]

  defp do_request(method, request) do
    _ = Application.ensure_all_started(:inets)
    _ = Application.ensure_all_started(:ssl)

    # :httpc wants charlist URLs / :httpc maunya URL charlist.
    request = put_elem(request, 0, String.to_charlist(elem(request, 0)))

    http_options = [
      timeout: 120_000,
      connect_timeout: 15_000,
      autoredirect: true,
      ssl: ssl_options()
    ]

    case :httpc.request(method, request, http_options, body_format: :binary) do
      {:ok, {{_version, status, _phrase}, _headers, body}} when status in 200..299 ->
        {:ok, body}

      {:ok, {{_version, status, _phrase}, _headers, body}} ->
        {:error, {:http, status, body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Verify the server certificate against the OS trust store (OTP 25+).
  # Verifikasi sertifikat server terhadap trust store OS (OTP 25+).
  defp ssl_options do
    if function_exported?(:public_key, :cacerts_get, 0) do
      [
        verify: :verify_peer,
        cacerts: :public_key.cacerts_get(),
        depth: 3,
        customize_hostname_check: [
          match_fun: :public_key.pkix_verify_hostname_match_fun(:https)
        ]
      ]
    else
      [verify: :verify_none]
    end
  end

  # --- JSON: OTP 27 :json, with a small encoder fallback ---
  # --- JSON: :json OTP 27, dengan encoder kecil sebagai fallback ---

  defp json_available?,
    do: Code.ensure_loaded?(:json) and function_exported?(:json, :encode, 1)

  defp encode_json(payload) do
    if json_available?() do
      payload |> :json.encode() |> IO.iodata_to_binary()
    else
      encode_fallback(payload)
    end
  end

  # Decoded map on OTP 27; raw JSON string on older OTP (documented above).
  # Map hasil decode di OTP 27; string JSON mentah di OTP lama.
  defp decode_json(body) do
    if json_available?() do
      :json.decode(body)
    else
      body
    end
  rescue
    _ -> body
  end

  # Minimal encoder for the payloads this module sends (maps, lists,
  # strings, integers, booleans, :null/nil). Only used without OTP 27 :json.
  # Encoder minimal untuk payload modul ini; hanya dipakai tanpa :json.
  defp encode_fallback(nil), do: "null"
  defp encode_fallback(:null), do: "null"
  defp encode_fallback(true), do: "true"
  defp encode_fallback(false), do: "false"
  defp encode_fallback(n) when is_integer(n), do: Integer.to_string(n)

  defp encode_fallback(s) when is_binary(s) do
    escaped =
      s
      |> String.replace("\\", "\\\\")
      |> String.replace("\"", "\\\"")
      |> String.replace("\n", "\\n")
      |> String.replace("\r", "\\r")
      |> String.replace("\t", "\\t")

    "\"" <> escaped <> "\""
  end

  defp encode_fallback(list) when is_list(list) do
    "[" <> Enum.map_join(list, ",", &encode_fallback/1) <> "]"
  end

  defp encode_fallback(map) when is_map(map) do
    inner =
      Enum.map_join(map, ",", fn {k, v} ->
        encode_fallback(to_string(k)) <> ":" <> encode_fallback(v)
      end)

    "{" <> inner <> "}"
  end
end
