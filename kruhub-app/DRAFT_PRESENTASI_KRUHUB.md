# Draf Prompt PPT Presentasi KruHub

Salin seluruh bagian **Prompt untuk model pembuat PPT** di bawah ini ke model LLM yang akan membuat presentasi. Draf disusun dari kode frontend Flutter, backend Laravel, README, dan pengujian fitur proyek KruHub.

---

## Prompt untuk model pembuat PPT

Buat presentasi berbahasa Indonesia mengenai aplikasi **KruHub**, dari latar belakang hingga penutup. Gunakan 12 slide, rasio 16:9, gaya profesional dan modern, ringkas, mudah dipahami audiens dosen, calon pengguna, atau pemangku kepentingan. Jangan mengarang statistik dampak, jumlah pengguna, hasil implementasi, atau klaim bahwa aplikasi sudah dipakai secara luas. Bila identitas tim, institusi, atau nama presenter tidak tersedia, gunakan placeholder yang jelas.

Gunakan aksen visual yang selaras dengan aplikasi: latar gelap, aksen hijau terang, tampilan kartu yang rapi, ikon sederhana, dan logo KruHub bila tersedia. Hindari paragraf panjang. Setiap slide memuat satu gagasan utama, 3–5 butir singkat, visual yang relevan, serta catatan pembicara 2–4 kalimat. Gunakan mockup konseptual jika screenshot produk tidak tersedia dan beri label “ilustrasi”. Jangan tampilkan data atau screenshot palsu seolah-olah itu data nyata.

### Slide 1 — Sampul

**Judul:** KruHub  
**Subjudul:** Aplikasi manajemen proyek dan kolaborasi tim  
**Tambahkan:** Nama presenter, institusi, dan tanggal sebagai placeholder.  
**Visual:** Logo KruHub, mockup ponsel sederhana, ilustrasi anggota tim yang bekerja pada satu proyek.  
**Catatan pembicara:** Perkenalkan KruHub sebagai platform untuk mengelola proyek, tugas, aset, dan koordinasi anggota dalam satu alur kerja.

### Slide 2 — Latar Belakang

**Judul:** Koordinasi proyek membutuhkan informasi yang terpusat  
**Poin:**
- Proyek melibatkan banyak anggota dengan tanggung jawab berbeda.
- Informasi tugas, progres, aset, dan keanggotaan dapat tersebar di berbagai kanal.
- Pembagian peran dan proses persetujuan perlu terlihat jelas.
- Koordinator membutuhkan ringkasan progres untuk membantu pemantauan.

**Visual:** Diagram ilustratif informasi proyek yang tersebar, lalu diarahkan ke satu ruang kerja KruHub.  
**Catatan pembicara:** Sampaikan ini sebagai konteks masalah umum dalam koordinasi tim. Jangan menyatakan bahwa persoalan ini telah diukur pada organisasi tertentu karena tidak ada data survei dalam repository.

### Slide 3 — Permasalahan dan Kebutuhan

**Judul:** Apa yang perlu dibantu oleh sebuah aplikasi proyek?  
**Poin:**
- Melihat status dan tenggat tugas dengan cepat.
- Mengetahui siapa yang bertanggung jawab dan siapa yang meninjau.
- Mengelola anggota berdasarkan proyek dan divisi.
- Mencatat aset proyek beserta status dan lokasi penggunaannya.
- Menerima pemberitahuan ketika ada aktivitas yang perlu ditindaklanjuti.

**Visual:** Lima ikon kebutuhan: tugas, peran, divisi, aset, notifikasi.  
**Catatan pembicara:** Hubungkan kebutuhan tersebut dengan fitur yang memang terdapat di aplikasi.

### Slide 4 — Tujuan dan Solusi KruHub

**Judul:** Satu aplikasi untuk alur kerja proyek dan tim  
**Poin:**
- Mengorganisasi proyek, divisi, dan anggota.
- Mengelola tugas dari penugasan sampai pengajuan hasil.
- Mencatat aset dan menyediakan alur review.
- Menampilkan ringkasan tugas, aset, dan anggota.
- Mendukung komunikasi melalui inbox notifikasi.

**Visual:** Hub diagram dengan KruHub di tengah yang terhubung ke Proyek, Tugas, Aset, Tim, dan Notifikasi.  
**Catatan pembicara:** Jelaskan KruHub sebagai sistem pendukung koordinasi; keputusan dan pelaksanaan proyek tetap dilakukan oleh tim.

### Slide 5 — Pengguna dan Struktur Peran

**Judul:** Akses mengikuti tanggung jawab di proyek  
**Poin:**
- **Admin platform:** mengelola akun, proyek, dan pengaturan platform.
- **Owner:** membuat proyek serta mengelola anggota dan pengaturan proyek.
- **Project lead:** membantu pengelolaan anggota dan operasional proyek.
- **Division lead:** mengelola atau meninjau pekerjaan pada divisinya.
- **Member:** menjalankan tugas dan mengakses ruang lingkup yang diberikan.

**Visual:** Bagan hierarki Admin → Owner/Project Lead → Division Lead/Member.  
**Catatan pembicara:** Terangkan bahwa role proyek dan role divisi disimpan terpisah. Anggota dapat meminta bergabung dengan kode proyek; permintaan dapat menunggu persetujuan sesuai pengaturan platform.

### Slide 6 — Fitur Inti: Dashboard dan Proyek

**Judul:** Ringkasan proyek dalam satu tampilan  
**Poin:**
- Dashboard menampilkan ringkasan jumlah tugas, status tugas, aset, dan anggota.
- Proyek memiliki informasi seperti jenis, status, klien, anggaran, tanggal, lokasi, tujuan, dan ruang lingkup.
- Owner atau project lead dapat mengatur proyek dan menambahkan divisi.
- Admin memiliki dashboard serta pengelolaan proyek lintas platform.

**Visual:** Mockup dashboard dengan kartu metrik tanpa angka faktual; beri label ilustrasi.  
**Catatan pembicara:** Angka pada contoh visual harus berupa placeholder atau contoh yang secara eksplisit diberi label, bukan disajikan sebagai data produksi.

### Slide 7 — Fitur Inti: Manajemen Tugas

**Judul:** Tugas memiliki penanggung jawab dan jalur review  
**Poin:**
- Tugas dapat dikaitkan dengan proyek dan divisi, memiliki assignee serta tenggat.
- Assignee mengirim ringkasan pekerjaan dan berkas hasil untuk diajukan.
- Hasil tugas memerlukan persetujuan owner dan division lead terkait.
- Jika ditolak, tugas dikembalikan ke status pengerjaan.
- Notifikasi membantu pihak terkait mengetahui pengajuan atau perubahan persetujuan.

**Visual:** Alur: Dibuat → Dikerjakan → Diajukan + berkas → Review owner dan division lead → Disetujui / Dikembalikan.  
**Catatan pembicara:** Tekankan bahwa pengajuan hasil dan persetujuan adalah alur yang berbeda dari sekadar mengubah status tugas.

### Slide 8 — Fitur Inti: Aset Proyek

**Judul:** Inventaris aset dengan status dan persetujuan  
**Poin:**
- Aset menyimpan nama, kategori, divisi, lokasi, deskripsi, dan foto opsional.
- Status aset mencakup Available, In Use, dan Maintenance.
- Aset baru masuk sebagai Pending untuk direview oleh pengelola proyek.
- Daftar aset dapat ditelusuri dengan pencarian dan filter.
- Aset dapat dikaitkan dengan tugas dalam proyek yang sama.

**Visual:** Kartu aset dengan label status serta alur “Ditambahkan → Pending → Review”.  
**Catatan pembicara:** Status ketersediaan aset berbeda dari status persetujuan aset.

### Slide 9 — Fitur Pendukung dan Transparansi

**Judul:** Notifikasi, preferensi, pengingat, dan checkpoint  
**Poin:**
- Inbox notifikasi mencatat pemberitahuan dan status sudah dibaca.
- Aplikasi memiliki preferensi bahasa, tema, dan notifikasi.
- Smart Tools dapat menjadwalkan pengingat lokal pada perangkat pembuatnya.
- Checkpoint lokasi dibagikan secara eksplisit setelah izin diaktifkan.
- Checkpoint menyimpan lokasi terbaru per anggota per proyek; bukan pelacakan latar belakang atau riwayat perjalanan.

**Visual:** Empat panel ikon: inbox, preferensi, pengingat lokal, checkpoint berbagi lokasi.  
**Catatan pembicara:** Jelaskan batasan privasi lokasi secara lugas. Pengingat lokal tidak disinkronkan ke perangkat lain.

### Slide 10 — Teknologi dan Arsitektur

**Judul:** Aplikasi klien dan API bekerja bersama  
**Poin:**
- **Frontend:** Flutter/Dart untuk aplikasi lintas platform.
- **Backend:** Laravel/PHP menyediakan REST API.
- **Autentikasi:** token Sanctum untuk endpoint terproteksi.
- **Data:** basis data relasional melalui Eloquent dan migrasi Laravel.
- Integrasi yang tampak pada kode mencakup Firebase Messaging, pemilih gambar/berkas, notifikasi lokal, dan geolokasi.

**Visual:** Flutter app ↔ REST API Laravel ↔ Database; cabang notifikasi dan layanan perangkat.  
**Catatan pembicara:** Jangan menyebut penyedia database produksi atau infrastruktur hosting tertentu; konfigurasi README yang tersedia berfokus pada pengembangan lokal dengan SQLite.

### Slide 11 — Status Implementasi dan Ruang Pengembangan

**Judul:** Fondasi fitur telah tersedia; validasi penggunaan menjadi langkah berikutnya  
**Poin:**
- Repository memuat alur akun, proyek, role, tugas, approval, aset, dashboard, notifikasi, admin, serta checkpoint.
- Skenario pengujian backend mencakup sejumlah alur penting seperti join approval, pembagian akses, submit tugas, dan review aset/tugas.
- Pengujian kode bukan pengganti uji kegunaan bersama pengguna.
- Pengembangan lanjutan dapat memprioritaskan uji pengguna, penyempurnaan UX, observabilitas, dan kesiapan deployment.

**Visual:** Tahapan “Implementasi fitur → Uji pengguna → Penyempurnaan → Deployment”.  
**Catatan pembicara:** Sebut status berdasarkan repository saja. Jangan mengklaim aplikasi sudah production-ready, digunakan organisasi, atau terbukti meningkatkan produktivitas tanpa bukti terpisah.

### Slide 12 — Penutup

**Judul:** KruHub membantu tim menjaga proyek tetap terorganisasi  
**Poin:**
- Proyek dan anggota terstruktur dalam satu ruang kerja.
- Tugas, aset, serta proses review tercatat dengan peran yang jelas.
- Dashboard dan notifikasi membantu tim mengikuti aktivitas proyek.
- **Terima kasih — Diskusi dan pertanyaan**

**Visual:** Ringkasan ikon fitur, logo KruHub, dan placeholder kontak atau QR demo.  
**Catatan pembicara:** Tutup dengan satu kalimat tentang tujuan KruHub, lalu buka sesi tanya jawab.

## Arahan tambahan untuk hasil PPT

- Tambahkan nomor slide dan judul yang konsisten.
- Batasi teks layar; pindahkan uraian ke catatan pembicara.
- Pakai diagram alur pada slide 5, 7, dan 10.
- Jangan membuat statistik, kutipan pengguna, studi kasus, atau metrik bisnis tanpa sumber.
- Bila memakai screenshot aplikasi, ambil dari aplikasi nyata. Jika tidak ada, gunakan mockup bertanda “ilustrasi”.
- Sertakan sumber internal singkat pada slide teknologi/status: “Sumber: repository kode KruHub (frontend Flutter, backend Laravel, README dan pengujian fitur).”

---

## Catatan akurasi untuk presenter

- README menyebut klien sebagai aplikasi KruHub mobile Flutter; proyek juga menyertakan target Flutter untuk web dan desktop, tetapi cakupan distribusi aktual tidak dibuktikan oleh kode saja.
- Backend menyediakan API Laravel dan petunjuk lokal menggunakan SQLite. Jangan menyimpulkan database atau hosting produksi.
- Pengingat task dijadwalkan lokal pada perangkat yang membuatnya dan tidak disinkronkan ke perangkat lain.
- Lokasi tidak dilacak di latar belakang. Pengguna mengaktifkan izin dan menekan tombol berbagi secara eksplisit; checkpoint adalah lokasi terbaru per anggota per proyek.
- Jangan masukkan kredensial admin contoh dari dokumentasi ke materi presentasi.
- Istilah status task pada endpoint/dashboard dan label UI dapat berbeda. Untuk diagram, gunakan istilah proses (“dikerjakan”, “diajukan”, “review”, “disetujui/dikembalikan”) kecuali screenshot yang digunakan menegaskan label tertentu.
