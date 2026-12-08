<?php

namespace Tests\Feature;

use App\Models\Team;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

class AdminUserSeederTest extends TestCase
{
    use RefreshDatabase;

    public function test_admin_seeder_creates_account_without_removing_existing_data(): void
    {
        $existingUser = User::factory()->create();
        $team = Team::create([
            'name' => 'Keep Existing Project',
            'team_code' => 'KRU-KEEP-001',
            'owner_id' => $existingUser->id,
        ]);

        $this->seed(\Database\Seeders\AdminUserSeeder::class);

        $admin = User::query()->where('email', 'admin@kruhub.com')->firstOrFail();
        $this->assertSame('admin', $admin->role);
        $this->assertTrue(Hash::check('password123', $admin->password));
        $this->assertDatabaseHas('users', ['id' => $existingUser->id]);
        $this->assertDatabaseHas('teams', ['id' => $team->id]);
    }

    public function test_admin_seeder_does_not_reset_an_existing_admin_password(): void
    {
        $existingAdmin = User::factory()->create([
            'email' => 'admin@kruhub.com',
            'role' => 'admin',
            'password' => Hash::make('keep-this-password'),
        ]);

        $this->seed(\Database\Seeders\AdminUserSeeder::class);

        $this->assertTrue(
            Hash::check('keep-this-password', $existingAdmin->fresh()->password),
        );
    }
}
