# RuangKampus

Aplikasi web peminjaman ruang kampus berbasis **Flutter Web** yang terintegrasi dengan **Firebase Authentication** dan **Cloud Firestore**, serta di-deploy ke **Vercel**.

## Fitur Utama

- **Autentikasi & Peran (`Pemohon`, `Pengelola`, `Satpam`):** Masuk menggunakan akun Firebase Auth dan memuat profil serta hak akses sesuai peran.
- **Direktori & CRUD Tempat (`venues`):**
  - Sinkronisasi *real-time* koleksi `venues` ke Firestore (dengan *seed* data awal otomatis bila kosong).
  - Pengelola dapat menambah tempat baru, mengedit detail/lokasi/kapasitas/fasilitas, mengubah status verifikasi (`verified`), serta menghapus tempat yang belum memiliki riwayat pengajuan.
  - Pemohon dapat mencari tempat berdasarkan kategori/kata kunci dan melihat agenda aktif maupun mendatang.
- **Peminjaman & Validasi Jadwal (`bookings`):**
  - Pengajuan peminjaman oleh Pemohon dengan validasi jadwal bentrok pada tempat aktif.
  - Peninjauan oleh Pengelola (**Setujui**, **Minta perbaikan**, **Tolak**) lengkap dengan catatan dan riwayat pengajuan, serta perbaikan ulang oleh Pemohon.
  - Daftar izin disetujui untuk pemeriksaan oleh Satpam.
- **Unggah & Peninjauan Surat Resmi:**
  - Pemohon dapat melampirkan berkas surat (`PDF`, `JPG`, `PNG`, maksimal `700 KB`) saat mengajukan atau memperbaiki pengajuan.
  - Pengelola dapat melihat *preview* gambar langsung atau membuka berkas PDF di tab baru browser.

## Teknologi 

1. Flutter dan Dart untuk pengembangan aplikasi.
2. Material Design untuk antarmuka.
3. shared_preferences untuk menyimpan data secara lokal.
4. Flutter Test untuk menguji aturan peminjaman dan alur antarmuka.

## Deployment & Akses Publik

- **URL Produksi Vercel:** `https://ruangkampus-final.vercel.app/`
- Pastikan domain Vercel sudah terdaftar pada **Firebase Console → Authentication → Settings → Authorized domains** agar autentikasi berjalan di browser HP maupun laptop.

## Menjalankan Secara Lokal

Unduh atau clone repositori ini lalu Buka folder yang berisi pubspec.yaml di Android Studio dan Nyalakan Emulator Android atau sambungkan perangkat Android, Buka Terminal dan jalankan :

1. Pastikan Flutter SDK dan dependensi sudah terpasang:
   ```bash
   flutter pub get

2. Jalankan aplikasi di browser Chrome:
    flutter run -d chrome

3. Build rilis web untuk deployment statis:
    flutter build web --release

## Anggota Tim
1. Muhammad Syafi'ul Mubarok
2. Muhammad Fahmi Yusuf
3. Athallah Rajendra Putra Juniarto
