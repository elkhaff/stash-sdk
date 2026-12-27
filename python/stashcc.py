"""stashcc — client Python untuk stash.cc.cd / Python client for stash.cc.cd.

Tanpa dependency (stdlib urllib). Upload biasa (tanpa enkripsi client-side;
enkripsi password hanya tersedia di SDK JavaScript).
Zero dependencies (stdlib urllib). Plain uploads only (no client-side
encryption; password encryption is JavaScript-SDK only).
"""
import hashlib
import json
import mimetypes
import os
import urllib.request
import uuid

BASE_URL = "https://stash.cc.cd"
_CHUNK = 2 * 1024 * 1024
_THRESHOLD = 4 * 1024 * 1024


class StashError(Exception):
    """Error dari server stash / Error returned by the stash server."""
    def __init__(self, message, status=None):
        super().__init__(message)
        self.status = status


def _request(path, data=None, headers=None, method=None):
    h = {"User-Agent": "stashcc-python/1.0"}; h.update(headers or {})
    req = urllib.request.Request(BASE_URL + path, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(req, timeout=120) as res:
            return json.loads(res.read().decode())
    except urllib.error.HTTPError as e:
        body = e.read().decode(errors="replace")
        try:
            msg = json.loads(body).get("message", body)
        except Exception:
            msg = body
        raise StashError(msg or f"stash request failed: {e.code}", e.code)


def _post_json(path, payload):
    return _request(path, json.dumps(payload).encode(), {"Content-Type": "application/json"}, "POST")


def _multipart(fields, file_field, filename, content, mime):
    boundary = "----stashcc" + uuid.uuid4().hex
    parts = []
    for k, v in fields.items():
        parts.append(f"--{boundary}\r\nContent-Disposition: form-data; name=\"{k}\"\r\n\r\n{v}\r\n".encode())
    parts.append(
        f"--{boundary}\r\nContent-Disposition: form-data; name=\"{file_field}\"; filename=\"{filename}\"\r\n"
        f"Content-Type: {mime}\r\n\r\n".encode() + content + b"\r\n"
    )
    parts.append(f"--{boundary}--\r\n".encode())
    return b"".join(parts), {"Content-Type": f"multipart/form-data; boundary={boundary}"}


def upload(path, expiry="1d", max_downloads=None):
    """Upload file / Upload a file. expiry: 5m|1h|1d|1mo|forever.
    max_downloads: 1|3|10. Mengembalikan dict berisi id, url, dl,
    delete_token (simpan, cuma muncul sekali) / Returns a dict with id, url,
    dl, delete_token (keep it, shown only once). Maks 50 MB."""
    data = open(path, "rb").read()
    name = os.path.basename(path)
    mime = mimetypes.guess_type(name)[0] or "application/octet-stream"
    sha = hashlib.sha256(data).hexdigest()
    if len(data) < _THRESHOLD:
        fields = {"expiry": expiry, "sha": sha}
        if max_downloads:
            fields["maxDownloads"] = str(max_downloads)
        body, headers = _multipart(fields, "file", name, data, mime)
        return _request("/api/upload", body, headers, "POST")
    upload_id = uuid.uuid4().hex[:22]
    total = (len(data) + _CHUNK - 1) // _CHUNK
    for i in range(total):
        fields = {"uploadId": upload_id, "index": str(i), "total": str(total)}
        if i == 0:
            fields["sha"] = sha
            fields["expiry"] = expiry
            if max_downloads:
                fields["maxDownloads"] = str(max_downloads)
        body, headers = _multipart(fields, "chunk", f"part-{i}", data[i*_CHUNK:(i+1)*_CHUNK], "application/octet-stream")
        res = _request("/api/upload/chunk", body, headers, "POST")
        if res.get("dedup"):
            return res
    return _post_json("/api/upload/finish", {
        "uploadId": upload_id, "total": total, "name": name, "mime": mime,
        "size": len(data), "sha": sha, "expiry": expiry,
        "maxDownloads": max_downloads, "encrypted": False,
        "origMime": None, "origName": None,
    })


def download(file_id, dest=None):
    """Unduh file / Download a file. Mengembalikan bytes; bila dest diisi,
    ditulis ke path itu / Returns bytes; writes to dest when given."""
    req = urllib.request.Request(f"{BASE_URL}/f/{file_id}?raw=1", headers={"User-Agent": "stashcc-python/1.0"})
    try:
        with urllib.request.urlopen(req, timeout=120) as res:
            data = res.read()
    except urllib.error.HTTPError as e:
        raise StashError(f"stash download failed: {e.code}", e.code)
    if dest:
        open(dest, "wb").write(data)
    return data


def remove(file_id, token):
    """Hapus file pakai delete_token / Delete a file with its delete_token."""
    return _post_json("/api/delete", {"id": file_id, "token": token})


def extend(file_id, token, expiry):
    """Perpanjang masa berlaku / Extend a file lifetime (5m|1h|1d|1mo|forever)."""
    return _post_json("/api/extend", {"id": file_id, "token": token, "expiry": expiry})


def album(ids):
    """Gabungkan 2-20 file jadi album / Combine 2-20 files into an album link."""
    return _post_json("/api/album", {"ids": list(ids)})


def report(file_id, reason, note=""):
    """Laporkan file / Report a file. reason: spam|malware|illegal|privacy|other."""
    return _post_json("/api/report", {"id": file_id, "reason": reason, "note": note})


def health():
    """Cek status layanan / Check service status. -> {"ok": bool, "checked_at": str}"""
    return _request("/api/health")
