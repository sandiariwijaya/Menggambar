# Cece Drawing

Aplikasi menggambar Android (HP & tablet) untuk anak 10 tahun ke atas. Dibuat dengan Flutter.

## Cara build APK lewat GitHub
1. Buat repository baru di GitHub, lalu upload SEMUA isi zip ini (termasuk folder `.github`).
2. Buka tab **Actions** → workflow **Build APK Cece Drawing** berjalan otomatis
   (atau klik **Run workflow**).
3. Setelah selesai (± 6–10 menit), buka hasil run → bagian **Artifacts** → unduh **CeceDrawing-APK**.
4. Pasang `CeceDrawing.apk` di HP/tablet.

## Struktur
- `lib/` kode aplikasi (welcome_page = halaman masuk, drawing_page = halaman menggambar)
- `assets/icon.png` ikon aplikasi, `assets/stickers/` stiker karakter K-Cute orisinal
- `android_overlay/` file Android khusus (ikon launcher, MainActivity.kt untuk simpan JPG ke Galeri)
  yang disalin otomatis saat build.

Hasil gambar disimpan sebagai JPG di Galeri, folder **Pictures/Cece Drawing**.
