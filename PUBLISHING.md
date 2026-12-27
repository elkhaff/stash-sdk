# Publishing stashcc ke registry lain / Publishing to other registries

Status 2026-12-27: nama `stashcc` bebas di semua registry di bawah.
Semua workflow publish trigger-nya `workflow_dispatch` saja (manual dari
tab Actions), versi diambil dari manifest tiap bahasa (semua 1.0.0).
File workflow di `.github/workflows/` harus dibuat lewat GitHub web UI
(connector tidak bisa push `.github/workflows/*`).

## Ringkasan / Summary

| Registry | Bahasa | Akun yang Steven buat | Setelah akun ada |
|---|---|---|---|
| PyPI | Python | Akun PyPI + pending publisher | Full otomatis (trusted publishing, tanpa token) |
| crates.io | Rust | Akun crates.io (login GitHub) + trusted publisher | Full otomatis (OIDC, token 30 menit) |
| RubyGems | Ruby | Akun RubyGems + trusted publisher | Full otomatis (OIDC) |
| NuGet | C# | Akun nuget.org (Microsoft) + trusted publishing policy + var `NUGET_USER` | Full otomatis (OIDC) |
| pub.dev | Dart | Akun Google + publish pertama manual / automated publishing | Otomatis setelah publish pertama |
| Hex | Elixir | Akun hex.pm + API key → secret `HEX_API_KEY` | Otomatis pakai secret |
| Packagist | PHP | Akun packagist.org + submit repo | **Mentok monorepo** (lihat bawah) |
| Maven Central | Java/Kotlin | Akun Sonatype + verifikasi namespace | Ribet, lihat bawah |

## Per registry

### PyPI — `publish-pypi.yml`
1. Daftar https://pypi.org/account/register/ (email elkhaff27@gmail.com), aktifkan 2FA (wajib).
2. Account settings → Publishing → Add a new pending publisher:
   PyPI Project Name `stashcc`, Owner `elkhaff`, Repository `stash-sdk`,
   Workflow `publish-pypi.yml`, Environment kosong.
3. Jalankan workflow dari tab Actions. Selesai, tanpa token selamanya.

### crates.io — `publish-crates.yml`
1. Login https://crates.io dengan GitHub elkhaff, verifikasi email.
2. Publish pertama harus manual dari lokal (`cargo publish` pakai API token
   dari Account Settings → API Tokens) karena trusted publisher hanya bisa
   dipasang di crate yang sudah ada. Alternatif: buat token, taruh sebagai
   secret sementara, publish sekali, lalu hapus.
3. Setelah crate ada: crate Settings → Trusted Publishing → GitHub,
   repo `elkhaff/stash-sdk`, workflow `publish-crates.yml`.
4. Berikutnya full otomatis OIDC.

### RubyGems — `publish-rubygems.yml`
1. Daftar https://rubygems.org/sign_up, aktifkan MFA (gemspec sudah
   `rubygems_mfa_required: true`).
2. Profile → Trusted publishers → Create: gem `stashcc` (pending publisher
   untuk gem baru didukung), repository `elkhaff/stash-sdk`,
   workflow `publish-rubygems.yml`.
3. Jalankan workflow. Full otomatis OIDC.

### NuGet — `publish-nuget.yml`
1. Daftar https://www.nuget.org (akun Microsoft/GitHub).
2. Username → Trusted Publishing → Add policy: Repository Owner `elkhaff`,
   Repository `stash-sdk`, Workflow `publish-nuget.yml`.
3. Di repo GitHub Settings → Secrets and variables → Actions → Variables,
   buat `NUGET_USER` = username nuget.org Steven.
4. Jalankan workflow. Full otomatis OIDC (API key temporer 1 jam).

### pub.dev — `publish-pub.yml`
1. Butuh akun Google; publish pertama `dart pub publish` dari lokal
   (login Google di browser) karena automated publishing baru bisa
   diaktifkan setelah package ada.
2. Setelah ada: pub.dev package Admin → Automated publishing → aktifkan
   GitHub Actions, repository `elkhaff/stash-sdk`, tag pattern bebas
   (workflow kita manual dispatch; pub.dev menerima OIDC dari workflow
   mana pun di repo itu bila diaktifkan tanpa tag pattern ketat —
   set tag pattern `v{{version}}` hanya bila nanti publish via tag).
3. Berikutnya workflow jalan sendiri.
Catatan: description sudah dipendekkan ke 128 karakter (syarat 60–180),
LICENSE + CHANGELOG.md + example/ sudah ditambah buat skor pub.dev.

### Hex — `publish-hex.yml`
1. Daftar https://hex.pm (email + password), konfirmasi email.
2. Dashboard → API keys → buat key dengan permission `api:write`
   (atau `package` publish), simpan sebagai secret repo `HEX_API_KEY`.
   Hex tidak punya trusted publishing OIDC.
3. Jalankan workflow. Otomatis selama secret ada.

### Packagist — PHP (belum ada workflow)
Packagist membaca `composer.json` di **root repo**, sedangkan kita
monorepo (`php/composer.json`). Pilihan:
- Buat repo terpisah `elkhaff/stashcc-php` hasil subtree split folder
  `php/`, submit ke packagist.org, pasang webhook GitHub → tiap tag
  rilis otomatis. Ini cara standar.
- Atau tetap from-source saja.
Akun: daftar https://packagist.org/register/ (bisa login GitHub),
submit URL repo split-nya. Nama `elkaff/stashcc` bebas.

### Maven Central — Java/Kotlin (kelayakan)
- Namespace sekarang `cc.stash` menuntut bukti kepemilikan domain
  `stash.cc` (DNS TXT di registrar stash.cc — bukan domain Steven,
  stash.cc.cd yang dia punya). Namespace yang realistis:
  `io.github.elkhaff` (verifikasi lewat repo GitHub publik, tanpa domain)
  atau `cd.stash` bila bisa pasang DNS TXT di stash.cc.cd.
- Syarat lain: akun Sonatype Central Portal, GPG signing semua artifact,
  sources + javadoc jar, POM lengkap (sudah hampir lengkap).
- Kesimpulan: bisa, tapi paling ribet dan ganti groupId. Rekomendasi:
  tunda, atau pakai `io.github.elkhaff` + plugin
  `com.vanniktech.maven.publish` di Gradle. Alternatif ringan:
  GitHub Packages Maven (sudah nyambung ke repo, tanpa verifikasi
  namespace) — konsumen butuh token GitHub buat download.

## Perbaikan manifest yang sudah dilakukan lokal (belum dipush)

- `LICENSE` disalin ke folder python/php/rust/ruby/dart/elixir/csharp/java/kotlin
  (crates.io, pub.dev, Hex, NuGet, gem butuh file lisensi di paket).
- Python: authors, classifiers, Issues URL.
- PHP: authors, support (issues/source).
- Rust: `readme`, `documentation` docs.rs, `include` whitelist.
- Ruby: LICENSE masuk `spec.files`, `rubygems_mfa_required`.
- Dart: description 202 → 128 karakter, topics, issue_tracker,
  CHANGELOG.md, example/stashcc_example.dart.
- Elixir: LICENSE masuk package files.
- C#: PackageReadmeFile + PackageLicenseFile (ganti expression),
  README/LICENSE di-pack.
