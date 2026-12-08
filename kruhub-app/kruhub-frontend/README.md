# KruHub mobile

## Menjalankan secara lokal

Jalankan backend sesuai petunjuk di `../kruhub-backend/README.md`, lalu jalankan
perintah berikut dari folder `kruhub-frontend`:

```powershell
flutter pub get
flutter run
```

Secara default aplikasi memakai `http://localhost:8000/api` di web, desktop,
dan simulator iOS; Android Emulator memakai `http://10.0.2.2:8000/api`.
Untuk perangkat Android fisik, arahkan ke alamat IP komputer di jaringan lokal:

```powershell
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000/api
```

Ganti alamat contoh dengan IP komputer yang menjalankan backend. Perangkat dan
komputer harus berada di jaringan yang sama, dan port 8000 harus diizinkan oleh
firewall.

Untuk memakai API lokal lain, atur `API_BASE_URL` dengan format
`http://<host>:<port>/api`.

### APK debug untuk uji coba

Bangun APK debug-signed dari PowerShell:

```powershell
flutter build apk --debug
```

Hasilnya tersedia di
`build\app\outputs\flutter-apk\app-debug.apk`. Konfigurasi default memakai
`10.0.2.2` pada Android Emulator; untuk perangkat fisik, sertakan
`--dart-define=API_BASE_URL=http://<IP-komputer>:8000/api` saat build. APK
debug hanya untuk pengujian lokal, bukan distribusi publik.

### Smart Tools

Pengingat task dijadwalkan sebagai notifikasi lokal di perangkat yang membuatnya;
pengingat dapat dibatalkan dari daftar pada halaman Smart Tools dan tidak
disinkronkan ke perangkat lain. Izin notifikasi harus aktif.

Checkpoint lokasi hanya dibagikan saat pengguna menekan **Bagikan** setelah
mengaktifkan izin berbagi lokasi di profil. Aplikasi tidak mengirim lokasi di
latar belakang; checkpoint terbaru dapat dihapus dari halaman Smart Tools.
