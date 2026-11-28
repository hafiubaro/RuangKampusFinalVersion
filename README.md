# RuangKampus v0.3.0

Aplikasi Flutter untuk demonstrasi peminjaman ruang kampus. Ada sembilan tempat, dengan peran demo Pemohon, Pengelola, dan Satpam. Informasi tempat lama berupa contoh. Lokasi, kapasitas, dan fasilitas untuk enam tempat baru belum diverifikasi.

| Peran | Alur utama |
| --- | --- |
| Pemohon | Cari tempat atau filter kategori, buka agenda, ajukan peminjaman, lalu pantau status dan catatan pengelola. |
| Pengelola | Buka antrean Menunggu, periksa detail, pilih tindakan, lalu konfirmasi keputusan. Penolakan dan permintaan perbaikan wajib disertai alasan. |
| Satpam | Buka izin yang telah disetujui, saring periode, atau cari dengan kode izin. Kode dapat disalin dari detail izin. |

## Android Studio

Ekstrak paket ke folder baru, lalu pilih **File → Open** dan buka folder `Source_Flutter` yang berisi `pubspec.yaml`. Pada Terminal, jalankan `flutter pub get`. Pilih perangkat atau emulator, lalu jalankan `lib/main.dart`. Hentikan proses app dari versi sebelumnya sebelum menjalankan proyek baru. Pengaturan SDK Android Studio tidak perlu dipindah.

## Jalankan dari Terminal

```text
flutter pub get
flutter devices
flutter run -d ID_PERANGKAT
```

Untuk Chrome, gunakan `flutter run -d chrome`. Untuk memeriksa kode, jalankan `dart analyze` dan `flutter test`.

## Anggota Tim

- Muhammad Syafi’ul Mubarok
- Muhammad Fahmi Yusuf
- Athallah Rajendra Putra Juniarto

## Batas demo

Peran dipilih dari kanan atas, tanpa autentikasi. Kode izin adalah referensi demo, bukan izin resmi. Data disimpan secara lokal pada perangkat/profil browser. Belum ada login, basis data bersama, unggah surat, atau sinkronisasi antarpengguna.
