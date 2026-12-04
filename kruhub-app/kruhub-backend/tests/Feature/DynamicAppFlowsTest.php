<?php

namespace Tests\Feature;

use App\Models\Team;
use App\Models\Task;
use App\Models\Asset;
use App\Models\Division;
use App\Models\User;
use Illuminate\Auth\Notifications\ResetPassword;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Notification;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class DynamicAppFlowsTest extends TestCase
{
    use RefreshDatabase;

    public function test_join_request_requires_review_and_approval_adds_member_as_regular_member(): void
    {
        $owner = User::factory()->create();
        $applicant = User::factory()->create();
        $team = Team::create([
            'name' => 'Review Project',
            'team_code' => 'KRU-REVIEW-001',
            'owner_id' => $owner->id,
        ]);
        $team->members()->attach($owner->id, ['role' => 'owner']);
        $division = Division::create([
            'team_id' => $team->id,
            'name' => 'Design',
            'slug' => 'design',
        ]);

        Sanctum::actingAs($applicant);
        $this->postJson('/api/teams/join', [
            'team_code' => $team->team_code,
            'role' => 'project_lead',
        ])->assertUnprocessable();
        $this->postJson('/api/teams/join', [
            'team_code' => $team->team_code,
            'division' => 'Self-assigned',
        ])->assertUnprocessable();
        $this->postJson('/api/teams/join', [
            'team_code' => $team->team_code,
        ])->assertStatus(202)
            ->assertJsonPath('status', 'pending');

        $this->assertDatabaseHas('team_join_requests', [
            'team_id' => $team->id,
            'user_id' => $applicant->id,
            'status' => 'pending',
        ]);
        $this->assertDatabaseMissing('team_user', [
            'team_id' => $team->id,
            'user_id' => $applicant->id,
        ]);
        $this->assertCount(1, $owner->notifications);

        $requestId = $team->joinRequests()->firstOrFail()->id;
        Sanctum::actingAs($owner);
        $this->patchJson(
            '/api/team/join-requests/'.$requestId,
            ['decision' => 'approved'],
            ['X-Project-ID' => (string) $team->id],
        )->assertUnprocessable();

        $this->patchJson(
            '/api/team/join-requests/'.$requestId,
            ['decision' => 'approved', 'division_id' => $division->id],
            ['X-Project-ID' => (string) $team->id],
        )->assertOk();

        $this->assertDatabaseHas('team_user', [
            'team_id' => $team->id,
            'user_id' => $applicant->id,
            'role' => 'member',
            'division_role' => 'member',
            'division_id' => $division->id,
        ]);
        $this->assertNotNull(
            $team->members()->where('users.id', $applicant->id)->firstOrFail()->pivot->division_id
        );
        $this->assertDatabaseHas('team_join_requests', [
            'id' => $requestId,
            'status' => 'approved',
        ]);
    }

    public function test_profile_preferences_and_notification_inbox_are_persisted(): void
    {
        $user = User::factory()->create();
        Sanctum::actingAs($user);

        $this->putJson('/api/user/preferences', [
            'preferences' => [
                'notifications_enabled' => false,
                'dark_mode' => false,
            ],
        ])->assertOk()
            ->assertJsonPath('preferences.notifications_enabled', false)
            ->assertJsonPath('preferences.dark_mode', false);

        $this->putJson('/api/user/profile', [
            'name' => 'Updated Profile',
            'position' => 'Designer',
        ])->assertOk()
            ->assertJsonPath('user.name', 'Updated Profile')
            ->assertJsonPath('user.position', 'Designer');

        $this->postJson('/api/notifications/send', [
            'title' => 'Profile update',
            'body' => 'A dynamic notification',
        ])->assertOk()
            ->assertJsonPath('push_sent', false);

        $response = $this->getJson('/api/notifications')->assertOk()
            ->assertJsonPath('0.title', 'Profile update');
        $notificationId = $response->json('0.id');

        $this->patchJson('/api/notifications/'.$notificationId.'/read')
            ->assertOk();
        $this->assertNotNull($user->notifications()->findOrFail($notificationId)->read_at);
    }

    public function test_admin_settings_control_registration_and_admin_project_api_is_live(): void
    {
        $admin = User::factory()->create(['role' => 'admin']);
        $owner = User::factory()->create();
        $team = Team::create([
            'name' => 'Editable Project',
            'team_code' => 'KRU-EDIT-001',
            'owner_id' => $owner->id,
        ]);
        Sanctum::actingAs($admin);

        $this->getJson('/api/admin/projects')
            ->assertOk()
            ->assertJsonPath('0.name', 'Editable Project');

        $this->putJson('/api/admin/projects/'.$team->id, [
            'project_status' => 'Active',
        ])->assertOk();
        $this->assertDatabaseHas('teams', [
            'id' => $team->id,
            'project_status' => 'Active',
        ]);

        $this->putJson('/api/admin/settings', [
            'allow_registrations' => false,
            'require_join_approval' => false,
        ])->assertOk()
            ->assertJsonPath('allow_registrations', false)
            ->assertJsonPath('require_join_approval', false);

        $this->postJson('/api/register', [
            'name' => 'New Account',
            'email' => 'new-account@example.test',
            'password' => 'password',
        ])->assertForbidden();

        $applicant = User::factory()->create();
        Sanctum::actingAs($applicant);
        $this->postJson('/api/teams/join', [
            'team_code' => $team->team_code,
        ])->assertOk()
            ->assertJsonPath('status', 'approved');
        $this->assertDatabaseHas('team_user', [
            'team_id' => $team->id,
            'user_id' => $applicant->id,
            'role' => 'member',
        ]);
    }

    public function test_project_creation_persists_configured_divisions(): void
    {
        $owner = User::factory()->create();
        Sanctum::actingAs($owner);

        $response = $this->postJson('/api/teams', [
            'name' => 'Division Project',
            'team_code' => 'KRU-DIV-001',
            'divisions' => ['General', 'Creative'],
        ])->assertCreated();

        $teamId = $response->json('data.id');
        $this->assertDatabaseHas('divisions', [
            'team_id' => $teamId,
            'name' => 'Creative',
        ]);
    }

    public function test_password_reset_link_can_be_requested_and_used(): void
    {
        Notification::fake();
        $user = User::factory()->create();

        $this->postJson('/api/forgot-password', [
            'email' => $user->email,
        ])->assertOk();

        $token = null;
        Notification::assertSentTo(
            $user,
            ResetPassword::class,
            function (ResetPassword $notification) use (&$token) {
                $token = $notification->token;

                return true;
            },
        );

        $this->get('/reset-password/'.$token.'?email='.urlencode($user->email))
            ->assertOk();
        $this->postJson('/api/reset-password', [
            'token' => $token,
            'email' => $user->email,
            'password' => 'new-password',
            'password_confirmation' => 'new-password',
        ])->assertOk();
    }

    public function test_project_records_are_not_readable_or_mutable_by_non_members(): void
    {
        $owner = User::factory()->create();
        $outsider = User::factory()->create();
        $team = Team::create([
            'name' => 'Private Project',
            'team_code' => 'KRU-PRIVATE-001',
            'owner_id' => $owner->id,
        ]);
        $team->members()->attach($owner->id, ['role' => 'owner']);
        $task = Task::create([
            'team_id' => $team->id,
            'title' => 'Private task',
            'division' => 'General',
            'status' => 'In Progress',
            'created_by' => $owner->id,
        ]);
        $asset = Asset::create([
            'team_id' => $team->id,
            'name' => 'Private asset',
            'category' => 'Equipment',
            'division' => 'General',
            'location' => 'Office',
            'created_by' => $owner->id,
        ]);

        Sanctum::actingAs($outsider);
        $headers = ['X-Project-ID' => (string) $team->id];

        $this->getJson('/api/tasks', $headers)->assertForbidden();
        $this->getJson('/api/assets', $headers)->assertForbidden();
        $this->getJson('/api/team/members', $headers)->assertForbidden();
        $this->getJson('/api/dashboard/summary', $headers)->assertForbidden();
        $this->putJson('/api/tasks/' . $task->id, ['title' => 'Changed'], $headers)
            ->assertForbidden();
        $this->deleteJson('/api/assets/' . $asset->id, [], $headers)
            ->assertForbidden();
    }

    public function test_member_updates_cannot_escalate_division_leads_or_assign_foreign_divisions(): void
    {
        $owner = User::factory()->create();
        $divisionLead = User::factory()->create();
        $member = User::factory()->create();
        $team = Team::create([
            'name' => 'Member Permissions Project',
            'team_code' => 'KRU-MEMBER-001',
            'owner_id' => $owner->id,
        ]);
        $team->members()->attach($owner->id, ['role' => 'owner']);
        $teamDivision = Division::create([
            'team_id' => $team->id,
            'name' => 'Design',
            'slug' => 'design',
        ]);
        $foreignDivision = Division::create([
            'team_id' => Team::create([
                'name' => 'Other Project',
                'team_code' => 'KRU-OTHER-001',
                'owner_id' => $owner->id,
            ])->id,
            'name' => 'Finance',
            'slug' => 'finance',
        ]);
        $team->members()->attach($divisionLead->id, [
            'role' => 'member',
            'division_role' => 'division_lead',
            'division_id' => $teamDivision->id,
        ]);
        $team->members()->attach($member->id, [
            'role' => 'member',
            'division_role' => 'member',
            'division_id' => $teamDivision->id,
        ]);
        $headers = ['X-Project-ID' => (string) $team->id];

        Sanctum::actingAs($divisionLead);
        $this->putJson('/api/team/members/'.$member->id, [
            'role' => 'owner',
        ], $headers)->assertForbidden();

        Sanctum::actingAs($owner);
        $this->putJson('/api/team/members/'.$owner->id, [
            'role' => 'member',
        ], $headers)->assertForbidden();

        $this->putJson('/api/team/members/'.$member->id, [
            'division_id' => $foreignDivision->id,
        ], $headers)->assertUnprocessable();
    }

    public function test_each_division_can_have_at_most_one_division_lead(): void
    {
        $owner = User::factory()->create();
        $firstMember = User::factory()->create();
        $secondMember = User::factory()->create();
        $team = Team::create([
            'name' => 'Division Lead Limit Project',
            'team_code' => 'KRU-DIVISION-001',
            'owner_id' => $owner->id,
        ]);
        $team->members()->attach($owner->id, ['role' => 'owner']);
        $division = Division::create([
            'team_id' => $team->id,
            'name' => 'Creative Media',
            'slug' => 'creative-media',
        ]);
        foreach ([$firstMember, $secondMember] as $member) {
            $team->members()->attach($member->id, [
                'role' => 'member',
                'division_role' => 'member',
                'division_id' => $division->id,
            ]);
        }

        Sanctum::actingAs($owner);
        $headers = ['X-Project-ID' => (string) $team->id];

        $this->putJson('/api/team/members/'.$firstMember->id, [
            'role' => 'member',
            'division_role' => 'division_lead',
        ], $headers)->assertOk();

        $this->putJson('/api/team/members/'.$secondMember->id, [
            'role' => 'member',
            'division_role' => 'division_lead',
        ], $headers)->assertStatus(409);

        $this->assertDatabaseHas('team_user', [
            'team_id' => $team->id,
            'user_id' => $firstMember->id,
            'role' => 'member',
            'division_role' => 'division_lead',
            'division_id' => $division->id,
        ]);

        $unassignedProjectLead = User::factory()->create();
        $team->members()->attach($unassignedProjectLead->id, [
            'role' => 'project_lead',
        ]);
        $this->putJson('/api/team/members/'.$unassignedProjectLead->id, [
            'role' => 'member',
            'division_role' => 'member',
        ], $headers)->assertUnprocessable();
    }

    public function test_division_lead_can_approve_records_only_for_their_division(): void
    {
        $owner = User::factory()->create();
        $divisionLead = User::factory()->create();
        $team = Team::create([
            'name' => 'Division Approval Project',
            'team_code' => 'KRU-DIVISION-002',
            'owner_id' => $owner->id,
        ]);
        $team->members()->attach($owner->id, ['role' => 'owner']);
        $creativeDivision = Division::create([
            'team_id' => $team->id,
            'name' => 'Creative Media',
            'slug' => 'creative-media',
        ]);
        Division::create([
            'team_id' => $team->id,
            'name' => 'Finance',
            'slug' => 'finance',
        ]);
        $team->members()->attach($divisionLead->id, [
            'role' => 'member',
            'division_role' => 'division_lead',
            'division_id' => $creativeDivision->id,
        ]);

        $creativeTask = Task::create([
            'team_id' => $team->id,
            'title' => 'Creative task',
            'division' => 'Creative Media',
            'status' => 'In Progress',
            'created_by' => $owner->id,
        ]);
        $financeTask = Task::create([
            'team_id' => $team->id,
            'title' => 'Finance task',
            'division' => 'Finance',
            'status' => 'In Progress',
            'created_by' => $owner->id,
        ]);
        $creativeAsset = Asset::create([
            'team_id' => $team->id,
            'name' => 'Creative camera',
            'category' => 'Equipment',
            'division' => 'Creative Media',
            'location' => 'Office',
            'created_by' => $owner->id,
        ]);
        $financeAsset = Asset::create([
            'team_id' => $team->id,
            'name' => 'Finance laptop',
            'category' => 'Equipment',
            'division' => 'Finance',
            'location' => 'Office',
            'created_by' => $owner->id,
        ]);

        Sanctum::actingAs($divisionLead);
        $headers = ['X-Project-ID' => (string) $team->id];

        $this->patchJson('/api/tasks/'.$creativeTask->id.'/approve', [
            'approval_status' => 'Approved',
        ], $headers)->assertOk();
        $this->patchJson('/api/tasks/'.$financeTask->id.'/approve', [
            'approval_status' => 'Approved',
        ], $headers)->assertForbidden();

        $this->patchJson('/api/assets/'.$creativeAsset->id.'/approve', [
            'approval_status' => 'Approved',
        ], $headers)->assertOk();
        $this->patchJson('/api/assets/'.$financeAsset->id.'/approve', [
            'approval_status' => 'Approved',
        ], $headers)->assertForbidden();
    }

    public function test_task_and_asset_approval_cannot_be_set_during_creation(): void
    {
        $owner = User::factory()->create();
        $team = Team::create([
            'name' => 'Approval Project',
            'team_code' => 'KRU-APPROVAL-001',
            'owner_id' => $owner->id,
        ]);
        $headers = ['X-Project-ID' => (string) $team->id];
        Sanctum::actingAs($owner);

        $this->postJson('/api/tasks', [
            'title' => 'Skip review',
            'approval_status' => 'Approved',
        ], $headers)->assertUnprocessable();

        $this->postJson('/api/assets', [
            'name' => 'Skip asset review',
            'category' => 'Equipment',
            'location' => 'Office',
            'approval_status' => 'Approved',
        ], $headers)->assertUnprocessable();

        $this->postJson('/api/tasks', [
            'title' => 'Needs review',
        ], $headers)->assertCreated()
            ->assertJsonPath('data.approval_status', 'Pending');
    }

    public function test_assignee_can_update_only_their_task_status(): void
    {
        $owner = User::factory()->create();
        $assignee = User::factory()->create();
        $team = Team::create([
            'name' => 'Task Progress Project',
            'team_code' => 'KRU-PROGRESS-001',
            'owner_id' => $owner->id,
        ]);
        $team->members()->attach($owner->id, ['role' => 'owner']);
        $team->members()->attach($assignee->id, ['role' => 'member']);
        $task = Task::create([
            'team_id' => $team->id,
            'title' => 'Assigned work',
            'division' => 'General',
            'status' => 'In Progress',
            'created_by' => $owner->id,
            'assignee_id' => $assignee->id,
        ]);
        Sanctum::actingAs($assignee);
        $headers = ['X-Project-ID' => (string) $team->id];

        $this->putJson('/api/tasks/' . $task->id, [
            'status' => 'Review',
        ], $headers)->assertOk();
        $this->assertDatabaseHas('tasks', [
            'id' => $task->id,
            'status' => 'Review',
        ]);

        $this->putJson('/api/tasks/' . $task->id, [
            'title' => 'Unauthorized title change',
        ], $headers)->assertForbidden();
    }
}
