# ARVE Agent App

Aplikasi Android (Flutter) untuk mengendalikan server ARVE Agent pribadi lewat API v1.

## Logo
Sumber logo ada di `assets/brand/arve-agent.svg`. Ikon peluncur Android (biasa dan adaptif) dan layar pembuka memakai logo yang sama.

## Fitur
- Login ke server sendiri (alamat bebas, tidak ada domain bawaan). Token disimpan di penyimpanan aman perangkat.
- Home: ringkasan tugas, persetujuan, pemakaian 14 hari, tombol emergency stop.
- Chat dengan agent atau CEO, jawaban mengalir langsung (SSE), kartu persetujuan di dalam chat, tombol Stop. Jawaban agent tampil rapi dari markdown: **tebal**, *miring*, judul, daftar, `kode`, blok kode, dan tautan yang bisa diketuk.
- Ngobrol selagi tugas berjalan (server 2.6.0 atau lebih baru): pekerjaan panjang berjalan di latar belakang, dan chat tetap bisa dipakai untuk bertanya progres atau meminta hal lain. Tugas latar belakang tampil di atas kolom chat dengan tombol **Arahkan** (kirim arahan baru) dan **Hentikan**. Hasilnya muncul sendiri di chat saat selesai (dicek tiap 4 detik selama ada tugas).
- Semua pekerjaan di latar belakang (server 2.7.0 atau lebih baru): kolom chat tidak pernah dikunci. Kirim pesan berikutnya kapan saja tanpa menunggu jawaban sebelumnya; beberapa jawaban bisa berjalan bersamaan. Setiap pesan yang sedang dikerjakan punya baris sendiri dengan tombol **Arahkan** dan **Hentikan**. Pesan berlampiran saat agent sibuk masuk antrean dan bisa dihentikan sebelum dikerjakan.
- Tasks: filter, cari, detail (hasil tugas juga tampil dari markdown), linimasa, batalkan.
- Agents: daftar dan ubah instruksi peran.
- Lainnya: Approvals, Automations, Usage, Koneksi (GitHub dan server MCP lain, mulai kosong dan ditambah sendiri), Audit logs, Settings (batas token, model hemat/kuat, perangkat login, info server, keluar).

## Mengunduh APK
Setiap push ke `main` membangun APK lewat GitHub Actions (workflow **Build APK**).
Buka tab Actions, pilih run terakhir yang hijau, unduh artifact `arve-agent-apk`.

APK ditandatangani kunci debug tetap (`android/app/debug.keystore`), jadi APK baru bisa dipasang menimpa yang lama. Kunci rilis dipakai bila secret berikut diisi di repo:
`ARVE_KEYSTORE_BASE64` (file .jks dalam base64), `ARVE_KEYSTORE_PASSWORD`, `ARVE_KEY_ALIAS`, `ARVE_KEY_PASSWORD`.
Jangan pernah commit file kunci rilis.

## Pengembangan
```
flutter pub get
flutter analyze
flutter test
flutter run
```
Butuh server ARVE Agent versi 2.0 atau lebih baru (endpoint `/api/v1`). Spesifikasi dan acuan desain ada di `docs/`.
