# Pendataan Warga RT (Flutter Android)

Starter source untuk scan foto/PDF KK → OCR offline → form koreksi → ekspor CSV → PDF rekap internal. Hasil PDF dengan sengaja bukan replika KK pemerintah dan diberi penanda tegas **BUKAN DOKUMEN RESMI**.

## Isi source

- `lib/main.dart` — UI Flutter dengan kontrol besar, scan kamera/galeri/PDF, edit/tambah/hapus anggota, ekspor CSV/PDF, pratinjau/print.
- `lib/models/resident.dart` — data warga dan representasi CSV.
- `lib/services/text_recognition_service.dart` — ML Kit Latin offline; PDF dirender per halaman.
- `lib/services/resident_parser.dart` — pencarian NIK 16 digit, nama/tanggal/Jenis kelamin secara heuristik.
- `lib/services/database_service.dart` — SQLite: simpan/muat data warga, NIK unik.
- `lib/services/csv_service.dart` — encode/decode CSV UTF-8 dengan BOM.
- `lib/services/resident_pdf_service.dart` — tabel rekap A4 landscape, multipage dan disclaimer.
- `test/resident_parser_test.dart` — test parser.

## Menjalankan

1. Pasang Flutter/Dart yang memenuhi `environment` di pubspec.
2. Buat scaffold Android: `flutter create --platforms=android --project-name pendataan_rt_flutter pendataan_rt_flutter`.
3. Salin folder `lib/`, `test/`, dan `pubspec.yaml` dari paket ini ke root scaffold (ganti file bernama sama).
4. Tambahkan permission legacy di manifest sesuai bagian berikut.
5. Jalankan `flutter pub get`, lalu `flutter test` dan `flutter run` pada perangkat Android.

Paket ini berisi source Flutter; direktori platform Android hasil `flutter create` tidak disertakan.

## Android permission / file access

Masukkan permission di bawah pada `android/app/src/main/AndroidManifest.xml`, di dalam elemen `<manifest>` dan di luar `<application>`:

```xml
<!-- Izin storage hanya untuk Android 9 (API 28) dan lebih lama. -->
<uses-permission
    android:name="android.permission.READ_EXTERNAL_STORAGE"
    android:maxSdkVersion="28" />
<uses-permission
    android:name="android.permission.WRITE_EXTERNAL_STORAGE"
    android:maxSdkVersion="28" />

<uses-feature
    android:name="android.hardware.camera"
    android:required="false" />
```

`image_picker` membuka aplikasi kamera sistem; untuk alur tersebut biasanya tidak perlu meminta permission `CAMERA` sendiri. `file_picker` memakai native file picker/Storage Access Framework sehingga pengguna memilih PDF/CSV tanpa akses seluruh penyimpanan. Penyimpanan ke folder Download publik memakai MediaStore lewat `file_saver`; Android 10+ tidak butuh `READ/WRITE_EXTERNAL_STORAGE` atau `MANAGE_EXTERNAL_STORAGE`. Jangan meminta akses “semua file” untuk skenario ini.

ML Kit plugin memerlukan Android minSdk 21. Pertahankan compile/target SDK sesuai versi Flutter dan plugin yang terpasang. Jika build gagal akibat konfigurasi SDK, cek persyaratan versi `google_mlkit_text_recognition` di pub.dev.

## Alur dan batasan

- OCR tidak mengirim gambar atau NIK ke server; proses berjalan di perangkat. Data tersimpan lokal di SQLite dan baru dikirim ke file saat ekspor (tidak ada server).
- Scan PDF merender maksimum 10 halaman awal menjadi gambar lalu menjalankan OCR. PDF berbasis teks dan halaman tambahan tidak diparse dengan ekstraksi teks native.
- Regex/heuristik hanya memberi draft. Tabel KK punya layout bervariasi; nama dan tanggal dapat salah atau kosong. Wajib verifikasi/edit sebelum ekspor.
- Tombol **Pilih CSV → Buat PDF** membaca CSV dengan urutan kolom yang dikeluarkan aplikasi. Tombol cetak menggunakan data yang sedang tampil di form.
- Data CSV/PDF berisi NIK dan data pribadi. Lindungi file Download, batasi akses dan bagikan hanya untuk tujuan yang sah.
