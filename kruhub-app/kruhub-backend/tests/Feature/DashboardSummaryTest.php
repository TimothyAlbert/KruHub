<?php

namespace Tests\Feature;

use App\Models\Team;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class DashboardSummaryTest extends TestCase
{
    use RefreshDatabase;

    public function test_admin_dashboard_summary_uses_live_project_data(): void
    {
        $admin = User::factory()->create(['role' => 'admin']);
        Team::create([
            'name' => 'Live Project',
            'team_code' => 'KRU-LIVE-001',
            'project_status' => 'Active',
            'owner_id' => $admin->id,
        ]);
        Sanctum::actingAs($admin);

        $this->getJson('/api/dashboard/summary')
            ->assertOk()
            ->assertJsonPath('stats.total_projects', 1)
            ->assertJsonPath('stats.active_projects', 1)
            ->assertJsonPath('stats.total_members', 1)
            ->assertJsonPath('projects.0.name', 'Live Project');
    }

    public function test_admin_can_edit_and_remove_another_account(): void
    {
        $admin = User::factory()->create(['role' => 'admin']);
        $account = User::factory()->create();
        Sanctum::actingAs($admin);

        $this->putJson('/api/admin/users/' . $account->id, [
            'name' => 'Updated Account',
        ])->assertOk();

        $this->assertDatabaseHas('users', [
            'id' => $account->id,
            'name' => 'Updated Account',
        ]);

        $this->deleteJson('/api/admin/users/' . $account->id)
            ->assertOk();

        $this->assertDatabaseMissing('users', ['id' => $account->id]);
    }
}
