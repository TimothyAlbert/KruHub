<?php

namespace Database\Seeders;

use App\Models\User;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Hash;
use RuntimeException;

class AdminUserSeeder extends Seeder
{
    public function run(): void
    {
        $email = trim((string) env('SEED_ADMIN_EMAIL', 'admin@kruhub.com'));
        if ($email === '') {
            throw new RuntimeException('SEED_ADMIN_EMAIL tidak boleh kosong.');
        }

        $existingUser = User::query()->where('email', $email)->first();
        if ($existingUser) {
            if (strtolower((string) $existingUser->role) !== 'admin') {
                throw new RuntimeException(
                    "Email {$email} sudah digunakan akun non-admin; akun tidak diubah.",
                );
            }

            $this->command?->info("Akun admin {$email} sudah ada; tidak diubah.");
            return;
        }

        $password = env('SEED_ADMIN_PASSWORD');
        if ($password === null || $password === '') {
            if (!app()->environment(['local', 'testing'])) {
                throw new RuntimeException(
                    'Atur SEED_ADMIN_PASSWORD sebelum membuat admin di lingkungan non-lokal.',
                );
            }

            $password = 'password123';
        }

        $minimumLength = app()->environment(['local', 'testing']) ? 6 : 12;
        if (strlen($password) < $minimumLength) {
            throw new RuntimeException(
                "SEED_ADMIN_PASSWORD harus memiliki minimal {$minimumLength} karakter.",
            );
        }

        User::query()->create([
            'name' => 'KruHub Backup Admin',
            'email' => $email,
            'password' => Hash::make($password),
            'role' => 'admin',
            'position' => 'Platform Administrator',
            'phone' => null,
            'bio' => 'Akun administrator platform.',
        ]);

        $this->command?->info("Akun admin berhasil dibuat: {$email}");
    }
}
