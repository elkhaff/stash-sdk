// Package stash adalah client Go untuk stash.cc.cd (stdlib saja).
// Package stash is a Go client for stash.cc.cd (standard library only).
// Upload biasa; enkripsi client-side hanya ada di SDK JavaScript.
// Plain uploads; client-side encryption is JavaScript-SDK only.
package stash

import (
	"bytes"
	"crypto/rand"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"io"
	"mime"
	"mime/multipart"
	"net/http"
	"os"
	"path/filepath"
	"strconv"
	"time"
)

// BaseURL adalah alamat layanan. BaseURL is the service address.
const BaseURL = "https://stash.cc.cd"

const (
	chunkSize = 2 * 1024 * 1024
	threshold = 4 * 1024 * 1024
)

var client = &http.Client{Timeout: 180 * time.Second}

// Result adalah hasil upload. Result is an upload result.
type Result struct {
	ID           string `json:"id"`
	URL          string `json:"url"`
	DL           string `json:"dl"`
	Preview      string `json:"preview"`
	QR           string `json:"qr"`
	Name         string `json:"name"`
	Size         int64  `json:"size"`
	Mime         string `json:"mime"`
	Sha          string `json:"sha"`
	Encrypted    bool   `json:"encrypted"`
	UploadedAt   int64  `json:"uploaded_at"`
	ExpiresAt    *int64 `json:"expires_at"`
	Dedup        bool   `json:"dedup"`
	DeleteToken  string `json:"delete_token"`
	MaxDownloads *int   `json:"max_downloads"`
}

func do(req *http.Request, out any) error {
	req.Header.Set("User-Agent", "stashcc-go/1.0")
	res, err := client.Do(req)
	if err != nil {
		return err
	}
	defer res.Body.Close()
	body, _ := io.ReadAll(res.Body)
	if res.StatusCode < 200 || res.StatusCode >= 300 {
		var e struct {
			Message string `json:"message"`
		}
		_ = json.Unmarshal(body, &e)
		if e.Message != "" {
			return fmt.Errorf("stash: %s", e.Message)
		}
		return fmt.Errorf("stash request failed: %d", res.StatusCode)
	}
	if out != nil {
		return json.Unmarshal(body, out)
	}
	return nil
}

func postJSON(path string, payload any, out any) error {
	b, _ := json.Marshal(payload)
	req, _ := http.NewRequest(http.MethodPost, BaseURL+path, bytes.NewReader(b))
	req.Header.Set("Content-Type", "application/json")
	return do(req, out)
}

func postMultipart(path string, fields map[string]string, fileField, filename string, content []byte, mimeType string, out any) error {
	var buf bytes.Buffer
	w := multipart.NewWriter(&buf)
	for k, v := range fields {
		_ = w.WriteField(k, v)
	}
	h := make(map[string][]string)
	h["Content-Disposition"] = []string{fmt.Sprintf(`form-data; name="%s"; filename="%s"`, fileField, filename)}
	h["Content-Type"] = []string{mimeType}
	part, err := w.CreatePart(h)
	if err != nil {
		return err
	}
	if _, err := part.Write(content); err != nil {
		return err
	}
	_ = w.Close()
	req, _ := http.NewRequest(http.MethodPost, BaseURL+path, &buf)
	req.Header.Set("Content-Type", w.FormDataContentType())
	return do(req, out)
}

// Upload mengupload file (maks 50 MB). expiry: 5m|1h|1d|1mo|forever.
// maxDownloads: 0 = tanpa batas, atau 1|3|10. Simpan DeleteToken, cuma
// muncul sekali.
// Upload uploads a file (max 50 MB). Keep DeleteToken, shown only once.
func Upload(path, expiry string, maxDownloads int) (*Result, error) {
	if expiry == "" {
		expiry = "1d"
	}
	data, err := os.ReadFile(path)
	if err != nil {
		return nil, err
	}
	name := filepath.Base(path)
	mimeType := mime.TypeByExtension(filepath.Ext(name))
	if mimeType == "" {
		mimeType = "application/octet-stream"
	}
	sum := sha256.Sum256(data)
	sha := hex.EncodeToString(sum[:])

	if len(data) < threshold {
		fields := map[string]string{"expiry": expiry, "sha": sha}
		if maxDownloads > 0 {
			fields["maxDownloads"] = strconv.Itoa(maxDownloads)
		}
		var res Result
		err := postMultipart("/api/upload", fields, "file", name, data, mimeType, &res)
		return &res, err
	}

	raw := make([]byte, 16)
	_, _ = rand.Read(raw)
	uploadID := hex.EncodeToString(raw)[:22]
	total := (len(data) + chunkSize - 1) / chunkSize
	for i := 0; i < total; i++ {
		end := (i + 1) * chunkSize
		if end > len(data) {
			end = len(data)
		}
		fields := map[string]string{
			"uploadId": uploadID,
			"index":    strconv.Itoa(i),
			"total":    strconv.Itoa(total),
		}
		if i == 0 {
			fields["sha"] = sha
			fields["expiry"] = expiry
			if maxDownloads > 0 {
				fields["maxDownloads"] = strconv.Itoa(maxDownloads)
			}
		}
		var res Result
		if err := postMultipart("/api/upload/chunk", fields, "chunk", fmt.Sprintf("part-%d", i), data[i*chunkSize:end], "application/octet-stream", &res); err != nil {
			return nil, err
		}
		if res.Dedup {
			return &res, nil
		}
	}
	var maxDL *int
	if maxDownloads > 0 {
		maxDL = &maxDownloads
	}
	var res Result
	err = postJSON("/api/upload/finish", map[string]any{
		"uploadId": uploadID, "total": total, "name": name, "mime": mimeType,
		"size": len(data), "sha": sha, "expiry": expiry, "maxDownloads": maxDL,
		"encrypted": false, "origMime": nil, "origName": nil,
	}, &res)
	return &res, err
}

// Download mengunduh file. Download downloads a file.
func Download(id string) ([]byte, error) {
	req, _ := http.NewRequest(http.MethodGet, BaseURL+"/f/"+id+"?raw=1", nil)
	req.Header.Set("User-Agent", "stashcc-go/1.0")
	res, err := client.Do(req)
	if err != nil {
		return nil, err
	}
	defer res.Body.Close()
	if res.StatusCode < 200 || res.StatusCode >= 300 {
		return nil, fmt.Errorf("stash download failed: %d", res.StatusCode)
	}
	return io.ReadAll(res.Body)
}

// Remove menghapus file pakai delete_token.
// Remove deletes a file with its delete_token.
func Remove(id, token string) error {
	return postJSON("/api/delete", map[string]string{"id": id, "token": token}, nil)
}

// Extend memperpanjang masa berlaku. Extend extends a file lifetime.
func Extend(id, token, expiry string) (map[string]any, error) {
	var out map[string]any
	err := postJSON("/api/extend", map[string]string{"id": id, "token": token, "expiry": expiry}, &out)
	return out, err
}

// Album menggabungkan 2-20 file. Album combines 2-20 files into one link.
func Album(ids []string) (map[string]any, error) {
	var out map[string]any
	err := postJSON("/api/album", map[string]any{"ids": ids}, &out)
	return out, err
}

// Report melaporkan file. Report reports a file.
func Report(id, reason, note string) error {
	return postJSON("/api/report", map[string]string{"id": id, "reason": reason, "note": note}, nil)
}

// Health mengecek status layanan. Health checks the service status.
func Health() (map[string]any, error) {
	req, _ := http.NewRequest(http.MethodGet, BaseURL+"/api/health", nil)
	var out map[string]any
	err := do(req, &out)
	return out, err
}
