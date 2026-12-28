# ARVE Agent App

Aplikasi Android (Flutter) untuk mengendalikan server ARVE Agent pribadi lewat API v1.

## Logo
Sumber logo ada di `assets/brand/arve-agent.svg`. Ikon peluncur Android (biasa dan adaptif) dan layar pembuka memakai logo yang sama.

## Fitur
- Login ke server sendiri (alamat bebas, tidak ada domain bawaan). Token disimpan di penyimpanan aman perangkat.
- Router model (1.0.17, server dengan `/api/v1/router`): **Setelan → Router model**. Lihat penyedia yang siap, isi API key (hanya dikirim ke server, tidak pernah ditampilkan lagi), buat beberapa combo, atur urutan model, tes, dan pilih yang dipakai. Server lama menampilkan petunjuk untuk `sudo arve update`.
- Dua tab (1.0.12): **Chat** untuk meminta apa saja dan **Tugas** untuk pekerjaan yang perlu waktu atau menunggu kamu. Selebihnya ada di **Setelan** (ikon di kanan atas).
- Tab Tugas: bagian **Menunggu kamu** (termasuk persetujuan), **Dikerjakan**, **Terjadwal** (jadwal aktif beserta frekuensinya), dan **Selesai**, dengan kolom cari. Penanda di tab menunjukkan jumlah yang menunggu.
- Topik (1.0.13, server dengan `/api/v1/topics`): deretan **Umum**, topikmu, dan **+ Topik** di atas chat. Tiap topik punya riwayat dan catatan pendek sendiri; ikon pensil mengubahnya, ikon label melepasnya (percakapannya tetap ada).
- Bicara (ikon mic): suara jadi teks di kotak pesan (bahasa Indonesia). Menekan **Kirim** mematikan mic, dan hasil suara yang datang terlambat tidak mengisi kotak lagi (1.0.14). Sejak 1.0.16 tombolnya langsung berubah saat diketuk, mesin suara disiapkan sejak aplikasi dibuka (bila izin mic sudah ada), dan mic berhenti sendiri setelah 2 detik diam (5 detik bila belum mulai bicara).
- Lebih tanggap (1.0.16): pesan langsung tampil saat **Kirim** ditekan (kembali ke kotak ketik bila gagal; pesan berlampiran tetap menunggu unggahan), pindah topik, riwayat, dan obrolan tugas yang pernah dibuka langsung tampil sambil diperbarui dari server, dan percakapan panjang langsung terbuka di pesan terbaru.
- Perintah "/" (1.0.15, server dengan `/api/v1/commands`): ketik `/` di kotak pesan untuk melihat daftar perintah seperti di Telegram, ketuk untuk mengisi, lalu **Kirim**. `/help` menampilkan semuanya.
- Edit skill (1.0.15): di **Setelan → Skill**, ketuk skill untuk membaca dan mengubah isi `SKILL.md`-nya, lalu **Simpan**. Skill milik proyek hanya bisa dilihat. **Perbarui** dari GitHub menimpa suntinganmu.
- Kepala Chat menampilkan token terpakai hari ini (dari catatan server, tanpa panggilan AI). Menu ⋮: percakapan baru, riwayat, mode CEO, mode bebas, dan hentikan semua (darurat).
- Setelan → Ringkasan dan pemakaian: kondisi agent, grafik token 14 hari, aktivitas terbaru, dan pemakaian per model.
- Chat dengan agent atau CEO, jawaban mengalir langsung (SSE), kartu izin di dalam chat (**Izinkan**, **Tolak**, dan **Selalu izinkan** yang menyimpan aturan tetap; tindakan batas keras ditandai 🔒 dan tidak punya tombol Selalu), tombol Stop. Jawaban agent tampil rapi dari markdown: **tebal**, *miring*, judul, daftar, `kode`, blok kode, dan tautan yang bisa diketuk.
- Ngobrol selagi tugas berjalan (server 2.6.0 atau lebih baru): pekerjaan panjang berjalan di latar belakang, dan chat tetap bisa dipakai untuk bertanya progres atau meminta hal lain. Tugas latar belakang tampil di atas kolom chat dengan tombol **Arahkan** (kirim arahan baru) dan **Hentikan**. Hasilnya muncul sendiri di chat saat selesai (dicek tiap 4 detik selama ada tugas).
- Semua pekerjaan di latar belakang (server 2.7.0 atau lebih baru): kolom chat tidak pernah dikunci. Kirim pesan berikutnya kapan saja tanpa menunggu jawaban sebelumnya; beberapa jawaban bisa berjalan bersamaan. Setiap pesan yang sedang dikerjakan punya baris sendiri dengan tombol **Arahkan** dan **Hentikan**. Pesan berlampiran saat agent sibuk masuk antrean dan bisa dihentikan sebelum dikerjakan.
- Tombol kirim (1.0.7): selagi pesan atau lampiran dikirim tombolnya berputar dan ada keterangan di atas kolom ketik, termasuk bila server lambat menjawab. Pesan kesalahan tidak lagi menutupi tombol kirim.
- Kartu tugas (1.0.10, server 2.17.0 atau lebih baru): pekerjaan latar belakang tampil sebagai kartu di chat dengan status dan progres langkah. Jawab pertanyaan tugas lewat tombol pilihan, beri izin (**Tolak**/**Izinkan**) langsung dari kartu, dan buka **obrolan tugas** untuk melihat hasil atau menambah arahan. Banner di Chat dan penanda di tab Tugas menunjukkan tugas yang menunggu kamu. Mode CEO belum membuat kartu tugas.
- Hasil jadwal (server 2.13.0+): laporan, isi aksi yang menunggu izin, dan filenya ada di percakapan **⏰ Hasil jadwal** di riwayat chat.
- Detail tugas: hasil (tampil dari markdown), pemakaian token, linimasa, batalkan.
- Setelan → Mode perusahaan: daftar divisi dan ubah instruksi peran. Di detail divisi ada **Alat divisi**: centang alat yang boleh dipakai (Baca file, Tulis file, Jalankan perintah, Internet, Ingatan, Koneksi, Claude Code, Gambar), lalu **Simpan alat** (server 2.9.0+). Alat yang tidak boleh untuk divisi itu, misalnya tulis/shell untuk CEO, tampil terkunci.
- Aturan izin (server 2.7.0 atau lebih baru): atur per jenis tindakan **Jangan pernah**, **Tanya dulu**, atau **Tidak usah tanya** (mis. `github:create_branch`, `github:*`, `shell:npm test`), ubah atau hapus aturan, dan lihat daftar batas keras (hapus data, uang, keamanan akun) yang selalu minta izin.
- Mode bebas (menu ⋮ di Chat, server 2.7.0+): agent bertindak tanpa bertanya selama 10 menit, 1 jam, atau sampai dimatikan. Banner di Chat menandai saat aktif. Batas keras tetap ditanya.
- Skill (1.0.8, server 2.14.0+): di **Setelan → Skill** tampil skill yang terpasang di server, dengan tombol **Perbarui** untuk yang punya sumber GitHub (mis. `poster-sosmed`). Aplikasi minta konfirmasi dulu karena suntinganmu di skill itu tertimpa.
- Pencari skill (1.0.9, server 2.15.0+): kolom cari di **Setelan → Skill**. Yang mencari server, bukan AI, jadi tanpa token. Ketuk **Lihat & pasang** untuk membaca sumber, daftar file, peringatan, dan isi SKILL.md, lalu **Pasang skill ini**. Server menolak bila isinya berubah setelah kamu lihat, dan tidak menimpa skill yang sudah ada. Isi `owner/repo` untuk melihat semua skill di satu repo GitHub publik.
- Notifikasi HP (1.0.11, server 2.19.0+): hasil jadwal, permintaan persetujuan, dan tugas latar belakang yang selesai, gagal, atau menunggu jawaban muncul di HP walau aplikasi ditutup. Pasang dari **Setelan → Server dan akun → Notifikasi HP** dengan dua file dari Firebase (password panel diminta lagi). APK tidak perlu dibangun ulang dan tidak memuat `google-services.json`; setelannya diambil dari server. Teks notifikasi umum, tanpa isi hasil. Ikut berhenti saat kamu keluar, sesi 30 hari habis, atau perangkat dicabut. Kalau aplikasi di-"Paksa berhenti" dari pengaturan HP, Android menahan notifikasi sampai aplikasi dibuka lagi.
- Setelan: Koneksi (GitHub dan server MCP lain, mulai kosong dan ditambah sendiri), Ringkasan dan pemakaian, Izin (aturan dan persetujuan), Skill, File, Server dan akun (batas token, model hemat/kuat, perangkat login, info server, keluar), Audit, Mode perusahaan, dan tombol Hentikan semua.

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
