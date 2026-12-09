# UMMetro Portal (SIAKAD & SPADA App)

Aplikasi mobile lintas platform (Android & iOS) berbasis Flutter yang menggabungkan portal **SPADA** (`https://spada.ummetro.ac.id/`) dan **SIAKAD** (`https://siakad.ummetro.ac.id/auth/login`) dalam satu aplikasi.

## Fitur Utama
- **Tab Terpadu SPADA & SIAKAD:** Pindah antara SPADA dan SIAKAD secara instan tanpa memuat ulang halaman yang sedang dibuka.
- **Sesi & Cookie Tersimpan:** Login berlangsung langsung ke server resmi UM Metro dan sesi tetap terjaga selama masih valid.
- **Upload & Unduh Berkas:** Mendukung pemilih berkas (`<input type="file">`) untuk pengumpulan tugas di SPADA serta pengunduhan berkas materi/KRS/KHS dengan dialog simpan/bagikan.
- **Notifikasi Deadline & Absen SPADA Otomatis:** Saat Anda login dan membuka SPADA di aplikasi, tugas, kuis, dan presensi mendatang otomatis terdeteksi dan dijadwalkan menjadi notifikasi HP (H-1 hari & H-2 jam, atau H-15 menit untuk sesi mendesak). Ketuk notifikasi untuk langsung membuka halaman aktivitas terkait.
- **Pengingat Jadwal Kuliah & Absen (Manual):** Notifikasi mingguan lokal yang disimpan di perangkat tanpa memerlukan server pihak ketiga.
- **Kontrol Navigasi Lengkap:** Tombol Kembali/Maju, *pull-to-refresh*, *loading bar*, pintasan cepat, buka di browser eksternal, dan hapus cache/cookie sesi.

## Lokasi SDK & Cache (Drive D)
Agar Drive `C:` tetap lega, seluruh komponen build ditempatkan di Drive `D:`:
- Flutter SDK: `D:\Dev\flutter`
- JDK 21: `D:\Dev\jdk-21`
- Android SDK: `D:\Dev\android-sdk`
- Pub Cache: `D:\Dev\pub-cache`
- Gradle Cache: `D:\Dev\gradle`

## Cara Build Android (`.apk`) di Windows
Jalankan skrip berikut dari root proyek:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\build-apk.ps1
```

Hasil APK rilis berada di:
`build\app\outputs\flutter-apk\app-release.apk`

## Cara Build iOS (`.ipa`)
Build `.ipa` membutuhkan **macOS + Xcode**. Proyek ini sudah dilengkapi konfigurasi cloud build:
1. **GitHub Actions:** `.github/workflows/build-ios-ipa.yml` (menghasilkan artefak `ummetro-portal-ios-unsigned.ipa` dan `app-release.apk` otomatis di runner `macos-latest` & `ubuntu-latest`).
2. **Codemagic:** `codemagic.yaml` (siap pakai dengan workflow `ummetro-ios-release`).

### Catatan Pemasangan di iPhone
- Jika belum memiliki akun Apple Developer berbayar (\$99/tahun), file `.ipa` unsigned dapat dipasang lewat tool sideload seperti **Sideloadly** atau **AltStore** (perlu *re-sign* berkala setiap 7 hari).
- Jika sudah memiliki akun Apple Developer berbayar, tambahkan *signing certificate* & *provisioning profile* di Xcode / Codemagic untuk distribusi lewat **TestFlight** atau **Ad-Hoc**.
