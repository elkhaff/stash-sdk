# Publishing stashcc ke registry lain / Publishing to other registries

Status 2026-12-28: `stashcc` 1.0.0 sudah terbit di PyPI, RubyGems.org,
Hex.pm (2026-12-28) dan pub.dev (2026-12-27), selain npm 1.4.4,
crates.io, NuGet, dan GitHub Packages yang terbit sebelumnya.
Yang belum: Packagist (PHP, mentok monorepo) dan Maven Central.
Semua workflow publish trigger-nya `workflow_dispatch` saja (manual dari
tab Actions), versi diambil dari manifest tiap bahasa (semua 1.0.0).
File workflow di `.github/workflows/` harus dibuat lewat GitHub web UI
(connector tidak bisa push `.github/workflows/*`).

## Ringkasan / Summary

| Registry | Bahasa | Akun yang Steven buat | Setelah akun ada |
|---|---|---|---|
| PyPI | Python | ✅ Terbit 1.0.0 (2026-12-28) | Full otomatis (trusted publishing, tanpa token) |
| crates.io | Rust | Akun crates.io (login GitHub) + trusted publisher | Full otomatis (OIDC, token 30 menit) |
| RubyGems | Ruby | ✅ Terbit 1.0.0 (2026-12-28) | Full otomatis (OIDC) |
| NuGet | C# | Akun nuget.org (Microsoft) + trusted publishing policy + var `NUGET_USER` | Full otomatis (OIDC) |
| pub.dev | Dart | ✅ Terbit 1.0.0 (2026-12-27) | Automated publishing GitHub Actions aktif |
| Hex | Elixir | ✅ Terbit 1.0.0 (2026-12-28) | Pakai secret `HEX_API_KEY` + approve staged release |
| Packagist | PHP | Akun packagist.org + submit repo | **Mentok monorepo** (lihat bawah) |
| Maven Central | Java/Kotlin | Akun Sonatype + verifikasi namespace | Ribet, lihat bawah |

## Per registry

### PyPI — `publish-pypi.yml` ✅ terbit 1.0.0 (2026-12-28)
Akun `elkaff27` + 2FA aktif. Publisher yang didaftarkan sebelum package ada
sudah aktif jadi trusted publisher setelah publish pertama sukses
(project `stashcc`, repo `elkhaff/stash-sdk`, workflow
`publish-pypi.yml`, environment kosong). Rilis berikutnya: naikkan
versi di `python/pyproject.toml`, jalankan workflow. Tanpa token.

### crates.io — `publish-crates.yml`
1. Login https://crates.io dengan GitHub elkhaff, verifikasi email.
2. Publish pertama harus manual dari lokal (`cargo publish` pakai API token
   dari Account Settings → API Tokens) karena trusted publisher hanya bisa
   dipasang di crate yang sudah ada. Alternatif: buat token, taruh sebagai
   secret sementara, publish sekali, lalu hapus.
3. Setelah crate ada: crate Settings → Trusted Publishing → GitHub,
   repo `elkhaff/stash-sdk`, workflow `publish-crates.yml`.
4. Berikutnya full otomatis OIDC.

### RubyGems — `publish-rubygems.yml` ✅ terbit 1.0.0 (2026-12-28)
Akun `elkaff27` + MFA aktif, trusted publisher terkonfigurasi
(gem `stashcc`, repository `elkhaff/stash-sdk`, workflow
`publish-rubygems.yml`). Workflow wajib menyebut owner ID:
`rubygems/configure-rubygems-credentials` dengan `owner: "260043"`
(syarat trusted publisher untuk gem baru saat publish pertama). Rilis
berikutnya: naikkan versi gemspec, jalankan workflow. Full OIDC.

### NuGet — `publish-nuget.yml`
1. Daftar https://www.nuget.org (akun Microsoft/GitHub).
2. Username → Trusted Publishing → Add policy: Repository Owner `elkhaff`,
   Repository `stash-sdk`, Workflow `publish-nuget.yml`.
3. Di repo GitHub Settings → Secrets and variables → Actions → Variables,
   buat `NUGET_USER` = username nuget.org Steven.
4. Jalankan workflow. Full otomatis OIDC (API key temporer 1 jam).

### pub.dev — `publish-pub.yml` ✅ terbit 1.0.0 (2026-12-27)
Publish pertama manual `dart pub publish` (login Google
elkhaff27@gmail.com). Automated publishing sudah aktif: GitHub
Actions, repository `elkhaff/stash-sdk`, tag pattern `v{{version}}`,
event push + workflow_dispatch, tanpa environment. Rilis berikutnya
jalankan workflow / push tag versi.
Catatan: description sudah dipendekkan ke 128 karakter (syarat 60–180),
LICENSE + CHANGELOG.md + example/ sudah ditambah buat skor pub.dev.

### Hex — `publish-hex.yml` ✅ terbit 1.0.0 (2026-12-28)
Akun `elkaff27` + 2FA aktif. Hex tidak punya trusted publishing
OIDC, jadi pakai API key `stash-sdk-publish` (permission publish)
yang disimpan sebagai secret repo `HEX_API_KEY`; key kedaluwarsa
2027-01-26, perbarui secret sebelum itu. Catatan: `mix hex.publish`
masuk staged release dulu — harus di-approve manual di
hex.pm/dashboard/staged-releases (minta kode 2FA) sebelum package
benar-benar live. Rilis berikutnya: naikkan versi `elixir/mix.exs`,
jalankan workflow, lalu approve staged release-nya.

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
