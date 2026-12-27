package stash_test

import (
    "os"
    "path/filepath"
    "testing"
    "time"
    stash "github.com/elkhaff/stash-sdk/go"
)

func TestSmoke(t *testing.T) {
    h, err := stash.Health()
    if err != nil { t.Fatal(err) }
    if ok, _ := h["ok"].(bool); !ok { t.Fatalf("health not ok: %v", h) }
    text := "stash-sdk smoke go " + time.Now().String()
    path := filepath.Join(t.TempDir(), "smoke.txt")
    if err := os.WriteFile(path, []byte(text), 0644); err != nil { t.Fatal(err) }
    res, err := stash.Upload(path, "5m", 0)
    if err != nil { t.Fatal(err) }
    defer stash.Remove(res.ID, res.DeleteToken)
    got, err := stash.Download(res.ID)
    if err != nil { t.Fatal(err) }
    if string(got) != text { t.Fatalf("download mismatch: %q", got) }
    t.Log("OK go", res.ID)
}
