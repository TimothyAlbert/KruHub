## KruHub backend

### Menjalankan secara lokal

Persyaratan: PHP 8.2+, Composer, dan ekstensi PDO SQLite.

Jalankan perintah berikut dari folder `kruhub-backend` di PowerShell:

```powershell
composer install
if (!(Test-Path .env)) { Copy-Item .env.example .env }
if (!(Test-Path database\local.sqlite)) { New-Item -ItemType File database\local.sqlite | Out-Null }
php artisan key:generate
php artisan migrate
php artisan serve --host=0.0.0.0 --port=8000
```

API lokal tersedia di `http://localhost:8000/api`; endpoint health check ada di
`http://localhost:8000/up`. File SQLite `database/local.sqlite` hanya untuk
pengembangan lokal dan tidak ikut disimpan ke Git.

Backend mendengarkan semua antarmuka jaringan supaya emulator/perangkat dapat
mengaksesnya. Untuk perangkat fisik, izinkan port 8000 di firewall lokal.
Jangan gunakan konfigurasi HTTP ini untuk server publik.

Fitur reset password mengirim tautan ke email. Untuk mengaktifkannya, isi
konfigurasi SMTP `MAIL_MAILER`, `MAIL_HOST`, `MAIL_PORT`, `MAIL_USERNAME`,
`MAIL_PASSWORD`, dan `MAIL_FROM_ADDRESS` di `.env`, serta pastikan `APP_URL`
mengarah ke alamat backend yang dapat dibuka dari perangkat penerima.

Migrasi menambahkan preferensi profil, inbox notifikasi, permintaan bergabung
project, dan pengaturan platform. Pengaturan persetujuan join aktif secara
default dan dapat diubah admin.

Untuk membuat akun admin tanpa menghapus data lain, jalankan seeder khusus:

```powershell
php artisan db:seed --class=AdminUserSeeder
```

Di lingkungan lokal/testing, akun baru memakai `admin@kruhub.com` dan password
`password123`. Email dapat diganti dengan `SEED_ADMIN_EMAIL`. Di lingkungan
non-lokal, wajib atur `SEED_ADMIN_PASSWORD` (minimal 12 karakter) terlebih
dahulu. Jika akun admin dengan email tersebut sudah ada, seeder membiarkannya
tetap tanpa mengubah password. `DatabaseSeeder` tetap berisi data demo dan
bersifat destruktif; jangan jalankan pada database berisi data penting.

Role project dan role divisi disimpan terpisah. Role project adalah owner,
project lead, atau member. Anggota dengan role project member harus berada
dalam satu divisi dan memiliki role divisi member atau division lead; satu
divisi hanya dapat memiliki maksimal satu division lead. Owner dan project
lead tidak memerlukan role divisi.

Admin dapat melihat daftar project yang dimiliki atau diikuti setiap akun
melalui detail `/api/admin/users/{user}` dan mengganti password akun melalui
`PUT /api/admin/users/{user}`. Owner dan project lead dapat mengubah pengaturan
project; field `new_divisions` pada `PUT /api/team` menambahkan divisi baru

Checkpoint lokasi disimpan sebagai satu lokasi terbaru per anggota per project,
bukan riwayat atau pelacakan latar belakang. Pengguna harus mengaktifkan izin
berbagi lokasi di profil dan menekan tombol Bagikan secara eksplisit. Owner dan
project lead dapat melihat checkpoint project; division lead hanya melihat
checkpoint divisinya; anggota hanya melihat checkpoint miliknya. Checkpoint
dihapus saat anggota dihapus, berpindah role/divisi, menghapus checkpoint
sendiri, atau menonaktifkan izin berbagi lokasi di profil.

### Pengujian

```powershell
php artisan test
```

---

<p align="center"><a href="https://laravel.com" target="_blank"><img src="https://raw.githubusercontent.com/laravel/art/master/logo-lockup/5%20SVG/2%20CMYK/1%20Full%20Color/laravel-logolockup-cmyk-red.svg" width="400" alt="Laravel Logo"></a></p>

<p align="center">
<a href="https://github.com/laravel/framework/actions"><img src="https://github.com/laravel/framework/workflows/tests/badge.svg" alt="Build Status"></a>
<a href="https://packagist.org/packages/laravel/framework"><img src="https://img.shields.io/packagist/dt/laravel/framework" alt="Total Downloads"></a>
<a href="https://packagist.org/packages/laravel/framework"><img src="https://img.shields.io/packagist/v/laravel/framework" alt="Latest Stable Version"></a>
<a href="https://packagist.org/packages/laravel/framework"><img src="https://img.shields.io/packagist/l/laravel/framework" alt="License"></a>
</p>

## About Laravel

Laravel is a web application framework with expressive, elegant syntax. We believe development must be an enjoyable and creative experience to be truly fulfilling. Laravel takes the pain out of development by easing common tasks used in many web projects, such as:

- [Simple, fast routing engine](https://laravel.com/docs/routing).
- [Powerful dependency injection container](https://laravel.com/docs/container).
- Multiple back-ends for [session](https://laravel.com/docs/session) and [cache](https://laravel.com/docs/cache) storage.
- Expressive, intuitive [database ORM](https://laravel.com/docs/eloquent).
- Database agnostic [schema migrations](https://laravel.com/docs/migrations).
- [Robust background job processing](https://laravel.com/docs/queues).
- [Real-time event broadcasting](https://laravel.com/docs/broadcasting).

Laravel is accessible, powerful, and provides tools required for large, robust applications.

## Learning Laravel

Laravel has the most extensive and thorough [documentation](https://laravel.com/docs) and video tutorial library of all modern web application frameworks, making it a breeze to get started with the framework. You can also check out [Laravel Learn](https://laravel.com/learn), where you will be guided through building a modern Laravel application.

If you don't feel like reading, [Laracasts](https://laracasts.com) can help. Laracasts contains thousands of video tutorials on a range of topics including Laravel, modern PHP, unit testing, and JavaScript. Boost your skills by digging into our comprehensive video library.

## Laravel Sponsors

We would like to extend our thanks to the following sponsors for funding Laravel development. If you are interested in becoming a sponsor, please visit the [Laravel Partners program](https://partners.laravel.com).

### Premium Partners

- **[Vehikl](https://vehikl.com)**
- **[Tighten Co.](https://tighten.co)**
- **[Kirschbaum Development Group](https://kirschbaumdevelopment.com)**
- **[64 Robots](https://64robots.com)**
- **[Curotec](https://www.curotec.com/services/technologies/laravel)**
- **[DevSquad](https://devsquad.com/hire-laravel-developers)**
- **[Redberry](https://redberry.international/laravel-development)**
- **[Active Logic](https://activelogic.com)**

## Contributing

Thank you for considering contributing to the Laravel framework! The contribution guide can be found in the [Laravel documentation](https://laravel.com/docs/contributions).

## Code of Conduct

In order to ensure that the Laravel community is welcoming to all, please review and abide by the [Code of Conduct](https://laravel.com/docs/contributions#code-of-conduct).

## Security Vulnerabilities

If you discover a security vulnerability within Laravel, please send an e-mail to Taylor Otwell via [taylor@laravel.com](mailto:taylor@laravel.com). All security vulnerabilities will be promptly addressed.

## License

The Laravel framework is open-sourced software licensed under the [MIT license](https://opensource.org/licenses/MIT).
