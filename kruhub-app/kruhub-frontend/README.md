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
