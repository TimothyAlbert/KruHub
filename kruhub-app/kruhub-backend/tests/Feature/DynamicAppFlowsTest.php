<?php

namespace Tests\Feature;

use App\Models\Team;
use App\Models\Task;
use App\Models\Asset;
use App\Models\Division;
use App\Models\User;
use Illuminate\Auth\Notifications\ResetPassword;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Facades\Storage;
use Illuminate\Http\UploadedFile;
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
                'language' => 'id',
            ],
        ])->assertOk()
            ->assertJsonPath('preferences.notifications_enabled', false)
            ->assertJsonPath('preferences.dark_mode', false)
            ->assertJsonPath('preferences.language', 'id');
        $this->putJson('/api/user/preferences', [
            'preferences' => ['language' => 'fr'],
        ])->assertUnprocessable();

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

    public function test_admin_can_view_a_users_projects_and_change_their_password(): void
    {
        $admin = User::factory()->create(['role' => 'admin']);
        $user = User::factory()->create();
        $otherOwner = User::factory()->create();

        $ownedProject = Team::create([
            'name' => 'Owned Project',
            'team_code' => 'KRU-OWNED-001',
            'owner_id' => $user->id,
        ]);
        $memberProject = Team::create([
            'name' => 'Member Project',
            'team_code' => 'KRU-MEMBER-001',
            'owner_id' => $otherOwner->id,
        ]);
        $memberProject->members()->attach($user->id, ['role' => 'project_lead']);

        Sanctum::actingAs($admin);

        $this->getJson('/api/admin/users/'.$user->id)
            ->assertOk()
            ->assertJsonCount(2, 'projects')
            ->assertJsonFragment([
                'id' => $ownedProject->id,
                'name' => 'Owned Project',
                'role' => 'owner',
            ])
            ->assertJsonFragment([
                'id' => $memberProject->id,
                'name' => 'Member Project',
                'role' => 'project_lead',
            ]);

        $this->putJson('/api/admin/users/'.$user->id, [
            'password' => 'new-secure-password',
        ])->assertOk();

        $this->assertTrue(
            Hash::check('new-secure-password', $user->fresh()->password),
        );

        Sanctum::actingAs($otherOwner);
        $this->getJson('/api/admin/users/'.$user->id)->assertForbidden();
        $this->putJson('/api/admin/users/'.$user->id, [
            'password' => 'not-authorized',
        ])->assertForbidden();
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

    public function test_project_owner_can_edit_project_and_add_divisions(): void
    {
        $owner = User::factory()->create();
        $team = Team::create([
            'name' => 'Editable Team Project',
            'team_code' => 'KRU-EDIT-TEAM-001',
            'owner_id' => $owner->id,
        ]);
        $team->members()->attach($owner->id, ['role' => 'owner']);
        $team->divisions()->create([
            'name' => 'General',
            'slug' => 'general',
        ]);

        Sanctum::actingAs($owner);

        $this->putJson(
            '/api/team',
            [
                'name' => 'Updated Team Project',
                'new_divisions' => ['Production', 'production', 'General'],
            ],
            ['X-Project-ID' => (string) $team->id],
        )->assertOk()
            ->assertJsonPath('data.name', 'Updated Team Project')
            ->assertJsonCount(2, 'data.divisions');

        $this->assertDatabaseHas('teams', [
            'id' => $team->id,
            'name' => 'Updated Team Project',
        ]);
        $this->assertDatabaseHas('divisions', [
            'team_id' => $team->id,
            'name' => 'Production',
            'slug' => 'production',
        ]);
        $this->assertDatabaseCount('divisions', 2);
    }

    public function test_project_member_cannot_edit_project_or_add_divisions(): void
    {
        $owner = User::factory()->create();
        $member = User::factory()->create();
        $team = Team::create([
            'name' => 'Member Restricted Project',
            'team_code' => 'KRU-RESTRICT-001',
            'owner_id' => $owner->id,
        ]);
        $team->members()->attach($member->id, ['role' => 'member']);

        Sanctum::actingAs($member);

        $this->putJson(
            '/api/team',
            [
                'name' => 'Unauthorized Change',
                'new_divisions' => ['Unauthorized Division'],
            ],
            ['X-Project-ID' => (string) $team->id],
        )->assertForbidden();

        $this->assertDatabaseMissing('teams', [
            'id' => $team->id,
            'name' => 'Unauthorized Change',
        ]);
        $this->assertDatabaseMissing('divisions', [
            'team_id' => $team->id,
            'name' => 'Unauthorized Division',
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

    public function test_member_position_can_be_cleared_with_a_null_value(): void
    {
        $owner = User::factory()->create();
        $member = User::factory()->create();
        $member->position = 'Designer';
        $member->save();
        $team = Team::create([
            'name' => 'Position Update Project',
            'team_code' => 'KRU-POSITION-001',
            'owner_id' => $owner->id,
        ]);
        $team->members()->attach($owner->id, ['role' => 'owner']);
        $division = Division::create([
            'team_id' => $team->id,
            'name' => 'Creative Media',
            'slug' => 'creative-media',
        ]);
        $team->members()->attach($member->id, [
            'role' => 'member',
            'division_role' => 'member',
            'division_id' => $division->id,
        ]);

        Sanctum::actingAs($owner);
        $this->putJson('/api/team/members/'.$member->id, [
            'position' => null,
        ], ['X-Project-ID' => (string) $team->id])
            ->assertOk();

        $this->assertNull($member->fresh()->position);
    }

    public function test_location_checkpoints_require_opt_in_and_are_scoped_by_project_role_and_division(): void
    {
        $owner = User::factory()->create();
        $divisionLead = User::factory()->create();
        $creativeMember = User::factory()->create();
        $financeMember = User::factory()->create();
        $outsideUser = User::factory()->create();
        $creativeMember->preferences = ['location_tracking' => false];
        $creativeMember->save();
        $financeMember->preferences = ['location_tracking' => true];
        $financeMember->save();

        $team = Team::create([
            'name' => 'Location Checkpoint Project',
            'team_code' => 'KRU-LOCATION-001',
            'owner_id' => $owner->id,
        ]);
        $creativeDivision = Division::create([
            'team_id' => $team->id,
            'name' => 'Creative Media',
            'slug' => 'creative-media',
        ]);
        $financeDivision = Division::create([
            'team_id' => $team->id,
            'name' => 'Finance',
            'slug' => 'finance',
        ]);
        $team->members()->attach($owner->id, ['role' => 'owner']);
        $team->members()->attach($divisionLead->id, [
            'role' => 'member',
            'division_role' => 'division_lead',
            'division_id' => $creativeDivision->id,
        ]);
        $team->members()->attach($creativeMember->id, [
            'role' => 'member',
            'division_role' => 'member',
            'division_id' => $creativeDivision->id,
        ]);
        $team->members()->attach($financeMember->id, [
            'role' => 'member',
            'division_role' => 'member',
            'division_id' => $financeDivision->id,
        ]);
        $headers = ['X-Project-ID' => (string) $team->id];

        Sanctum::actingAs($creativeMember);
        $this->postJson('/api/team/location-checkpoints', [
            'latitude' => -6.2,
            'longitude' => 106.8,
        ], $headers)->assertForbidden();
        $this->putJson('/api/user/preferences', [
            'preferences' => ['location_tracking' => true],
        ])->assertOk();
        $this->postJson('/api/team/location-checkpoints', [
            'latitude' => -6.2,
            'longitude' => 106.8,
        ], $headers)->assertOk();
        $this->postJson('/api/team/location-checkpoints', [
            'latitude' => 91,
            'longitude' => 106.8,
        ], $headers)->assertUnprocessable();
        $this->getJson('/api/team/location-checkpoints', $headers)
            ->assertOk()
            ->assertJsonCount(1)
            ->assertJsonPath('0.name', $creativeMember->name);

        $creativeMember->preferences = ['location_tracking' => false];
        $creativeMember->save();
        $this->postJson('/api/team/location-checkpoints', [
            'latitude' => -6.2,
            'longitude' => 106.8,
        ], $headers)->assertForbidden();

        $financeMember->preferences = ['location_tracking' => true];
        $financeMember->save();
        Sanctum::actingAs($financeMember);
        $this->postJson('/api/team/location-checkpoints', [
            'latitude' => -7.2,
            'longitude' => 110.4,
        ], $headers)->assertOk();

        Sanctum::actingAs($divisionLead);
        $this->getJson('/api/team/location-checkpoints', $headers)
            ->assertOk()
            ->assertJsonCount(1)
            ->assertJsonPath('0.name', $creativeMember->name);

        Sanctum::actingAs($owner);
        $this->getJson('/api/team/location-checkpoints', $headers)
            ->assertOk()
            ->assertJsonCount(2);

        Sanctum::actingAs($creativeMember);
        $this->putJson('/api/user/preferences', [
            'preferences' => ['location_tracking' => false],
        ])->assertOk();
        $this->assertDatabaseMissing('team_location_checkpoints', [
            'team_id' => $team->id,
            'user_id' => $creativeMember->id,
        ]);

        Sanctum::actingAs($financeMember);
        $this->deleteJson('/api/team/location-checkpoints', [], $headers)
            ->assertOk();
        $this->assertDatabaseMissing('team_location_checkpoints', [
            'team_id' => $team->id,
            'user_id' => $financeMember->id,
        ]);

        Sanctum::actingAs($outsideUser);
        $this->getJson('/api/team/location-checkpoints', $headers)
            ->assertForbidden();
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
            'status' => 'Done',
            'created_by' => $owner->id,
            'approval_status' => 'Pending',
        ]);
        $financeTask = Task::create([
            'team_id' => $team->id,
            'title' => 'Finance task',
            'division' => 'Finance',
            'status' => 'Done',
            'created_by' => $owner->id,
            'approval_status' => 'Pending',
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

    public function test_asset_edit_and_detail_access_follow_project_and_division_roles(): void
    {
        $owner = User::factory()->create();
        $projectLead = User::factory()->create();
        $divisionLead = User::factory()->create();
        $divisionMember = User::factory()->create();
        $team = Team::create([
            'name' => 'Asset Access Project',
            'team_code' => 'KRU-ASSET-ACCESS-001',
            'owner_id' => $owner->id,
        ]);
        $team->members()->attach($owner->id, ['role' => 'owner']);
        $team->members()->attach($projectLead->id, ['role' => 'project_lead']);
        $design = Division::create([
            'team_id' => $team->id,
            'name' => 'Design',
            'slug' => 'design',
        ]);
        Division::create([
            'team_id' => $team->id,
            'name' => 'Finance',
            'slug' => 'finance',
        ]);
        $team->members()->attach($divisionLead->id, [
            'role' => 'member',
            'division_role' => 'division_lead',
            'division_id' => $design->id,
        ]);
        $team->members()->attach($divisionMember->id, [
            'role' => 'member',
            'division_id' => $design->id,
        ]);
        $designAsset = Asset::create([
            'team_id' => $team->id,
            'name' => 'Design Camera',
            'category' => 'Equipment',
            'division' => 'Design',
            'location' => 'Studio',
            'description' => 'Camera for the design team.',
            'created_by' => $owner->id,
        ]);
        $financeAsset = Asset::create([
            'team_id' => $team->id,
            'name' => 'Finance Laptop',
            'category' => 'Equipment',
            'division' => 'Finance',
            'location' => 'Office',
            'created_by' => $owner->id,
        ]);
        $headers = ['X-Project-ID' => (string) $team->id];

        Sanctum::actingAs($divisionLead);
        $this->getJson('/api/assets/'.$designAsset->id, $headers)
            ->assertOk()
            ->assertJsonPath('description', 'Camera for the design team.');
        $this->getJson('/api/assets/'.$financeAsset->id, $headers)
            ->assertForbidden();
        $this->putJson('/api/assets/'.$designAsset->id, [
            'name' => 'Design Camera Updated',
        ], $headers)->assertOk();
        $this->putJson('/api/assets/'.$designAsset->id, [
            'division' => 'Finance',
        ], $headers)->assertForbidden();
        $this->putJson('/api/assets/'.$financeAsset->id, [
            'name' => 'Finance Laptop Updated',
        ], $headers)->assertForbidden();

        Sanctum::actingAs($divisionMember);
        $this->putJson('/api/assets/'.$designAsset->id, [
            'name' => 'Member Cannot Edit',
        ], $headers)->assertForbidden();

        Sanctum::actingAs($projectLead);
        $this->putJson('/api/assets/'.$financeAsset->id, [
            'name' => 'Finance Laptop Updated',
        ], $headers)->assertOk();

        Sanctum::actingAs($owner);
        $this->putJson('/api/assets/'.$financeAsset->id, [
            'name' => 'Owner Updated Finance Laptop',
        ], $headers)->assertOk();
    }

    public function test_task_and_asset_approval_cannot_be_set_during_creation(): void
    {
        $owner = User::factory()->create();
        $team = Team::create([
            'name' => 'Approval Project',
            'team_code' => 'KRU-APPROVAL-001',
            'owner_id' => $owner->id,
        ]);
        $team->members()->attach($owner->id, ['role' => 'owner']);
        $assignee = User::factory()->create();
        $general = Division::create([
            'team_id' => $team->id,
            'name' => 'General',
            'slug' => 'general',
        ]);
        $team->members()->attach($assignee->id, [
            'role' => 'member',
            'division_id' => $general->id,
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
            'division' => 'General',
            'assignee_id' => $assignee->id,
        ], $headers)->assertCreated()
            ->assertJsonPath('data.status', 'Assigned')
            ->assertJsonPath('data.approval_status', 'Not Submitted');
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
        $division = Division::create([
            'team_id' => $team->id,
            'name' => 'General',
            'slug' => 'general',
        ]);
        $team->members()->attach($assignee->id, [
            'role' => 'member',
            'division_id' => $division->id,
        ]);
        $task = Task::create([
            'team_id' => $team->id,
            'title' => 'Assigned work',
            'division' => 'General',
            'status' => 'Assigned',
            'created_by' => $owner->id,
            'assignee_id' => $assignee->id,
        ]);
        Sanctum::actingAs($assignee);
        $headers = ['X-Project-ID' => (string) $team->id];

        $this->putJson('/api/tasks/' . $task->id, [
            'status' => 'On Progress',
        ], $headers)->assertOk();
        $this->assertDatabaseHas('tasks', [
            'id' => $task->id,
            'status' => 'On Progress',
        ]);

        $this->putJson('/api/tasks/' . $task->id, [
            'status' => 'Done',
        ], $headers)->assertUnprocessable();
        $this->putJson('/api/tasks/' . $task->id, [
            'status' => 'On Progress',
        ], $headers)->assertUnprocessable();

        $this->putJson('/api/tasks/' . $task->id, [
            'title' => 'Unauthorized title change',
        ], $headers)->assertForbidden();
    }

    public function test_task_creation_is_limited_to_project_owner_and_task_division_lead(): void
    {
        $owner = User::factory()->create();
        $divisionLead = User::factory()->create();
        $projectLead = User::factory()->create();
        $designMember = User::factory()->create();
        $financeMember = User::factory()->create();
        $team = Team::create([
            'name' => 'Task Creation Project',
            'team_code' => 'KRU-TASK-CREATE-001',
            'owner_id' => $owner->id,
        ]);
        $team->members()->attach($owner->id, ['role' => 'owner']);
        $design = Division::create([
            'team_id' => $team->id,
            'name' => 'Design',
            'slug' => 'design',
        ]);
        $finance = Division::create([
            'team_id' => $team->id,
            'name' => 'Finance',
            'slug' => 'finance',
        ]);
        $team->members()->attach($divisionLead->id, [
            'role' => 'member',
            'division_role' => 'division_lead',
            'division_id' => $design->id,
        ]);
        $team->members()->attach($projectLead->id, ['role' => 'project_lead']);
        $team->members()->attach($designMember->id, [
            'role' => 'member',
            'division_id' => $design->id,
        ]);
        $team->members()->attach($financeMember->id, [
            'role' => 'member',
            'division_id' => $finance->id,
        ]);
        $headers = ['X-Project-ID' => (string) $team->id];
        $taskPayload = [
            'title' => 'Prepare design assets',
            'division' => 'Design',
            'assignee_id' => $designMember->id,
        ];

        Sanctum::actingAs($divisionLead);
        $this->postJson('/api/tasks', $taskPayload, $headers)
            ->assertCreated()
            ->assertJsonPath('data.status', 'Assigned')
            ->assertJsonPath('data.approval_status', 'Not Submitted');
        $this->postJson('/api/tasks', [
            ...$taskPayload,
            'division' => 'Finance',
            'assignee_id' => $financeMember->id,
        ], $headers)->assertForbidden();

        Sanctum::actingAs($projectLead);
        $this->postJson('/api/tasks', $taskPayload, $headers)->assertForbidden();

        Sanctum::actingAs($designMember);
        $this->postJson('/api/tasks', $taskPayload, $headers)->assertForbidden();

        Sanctum::actingAs($owner);
        $this->postJson('/api/tasks', [
            ...$taskPayload,
            'division' => 'Finance',
            'assignee_id' => $financeMember->id,
        ], $headers)->assertCreated();
        $this->postJson('/api/tasks', [
            ...$taskPayload,
            'assignee_id' => $financeMember->id,
        ], $headers)->assertUnprocessable();
    }

    public function test_assignee_must_submit_a_summary_and_file_before_approval(): void
    {
        Storage::fake('local');
        $owner = User::factory()->create();
        $divisionLead = User::factory()->create();
        $assignee = User::factory()->create();
        $team = Team::create([
            'name' => 'Task Submission Project',
            'team_code' => 'KRU-TASK-SUBMIT-001',
            'owner_id' => $owner->id,
        ]);
        $team->members()->attach($owner->id, ['role' => 'owner']);
        $division = Division::create([
            'team_id' => $team->id,
            'name' => 'Design',
            'slug' => 'design',
        ]);
        $team->members()->attach($divisionLead->id, [
            'role' => 'member',
            'division_role' => 'division_lead',
            'division_id' => $division->id,
        ]);
        $team->members()->attach($assignee->id, [
            'role' => 'member',
            'division_id' => $division->id,
        ]);
        $task = Task::create([
            'team_id' => $team->id,
            'title' => 'Prepare design assets',
            'division' => 'Design',
            'status' => 'Assigned',
            'created_by' => $owner->id,
            'assignee_id' => $assignee->id,
            'approval_status' => 'Not Submitted',
        ]);
        $headers = ['X-Project-ID' => (string) $team->id];
        Sanctum::actingAs($assignee);

        $this->putJson('/api/tasks/'.$task->id, [
            'status' => 'On Progress',
        ], $headers)->assertOk();
        $this->post('/api/tasks/'.$task->id.'/submit', [
            'submission_note' => 'Finished the requested designs.',
        ], $headers + ['Accept' => 'application/json'])->assertUnprocessable();

        $this->post('/api/tasks/'.$task->id.'/submit', [
            'submission_note' => 'Finished the requested designs.',
            'submission_file' => UploadedFile::fake()->create(
                'design.pdf',
                5,
                'application/pdf',
            ),
        ], $headers + ['Accept' => 'application/json'])->assertOk()
            ->assertJsonPath('data.status', 'Done')
            ->assertJsonPath('data.approval_status', 'Pending')
            ->assertJsonPath('data.submission_note', 'Finished the requested designs.');

        $savedTask = $task->fresh();
        $this->assertNotNull($savedTask->submission_file_path);
        Storage::disk('local')->assertExists($savedTask->submission_file_path);
        $this->get('/api/tasks/'.$task->id.'/submission-file', $headers)
            ->assertOk()
            ->assertHeader('content-disposition');
        $this->putJson('/api/tasks/'.$task->id, [
            'status' => 'On Progress',
        ], $headers)->assertUnprocessable();
    }

    public function test_task_requires_approval_from_both_roles_and_rejection_reopens_it(): void
    {
        Storage::fake('local');
        $owner = User::factory()->create();
        $divisionLead = User::factory()->create();
        $assignee = User::factory()->create();
        $team = Team::create([
            'name' => 'Task Approval Workflow',
            'team_code' => 'KRU-TASK-APPROVE-001',
            'owner_id' => $owner->id,
        ]);
        $team->members()->attach($owner->id, ['role' => 'owner']);
        $division = Division::create([
            'team_id' => $team->id,
            'name' => 'Design',
            'slug' => 'design',
        ]);
        $team->members()->attach($divisionLead->id, [
            'role' => 'member',
            'division_role' => 'division_lead',
            'division_id' => $division->id,
        ]);
        $team->members()->attach($assignee->id, [
            'role' => 'member',
            'division_id' => $division->id,
        ]);
        $task = Task::create([
            'team_id' => $team->id,
            'title' => 'Prepare design assets',
            'division' => 'Design',
            'status' => 'Done',
            'created_by' => $owner->id,
            'assignee_id' => $assignee->id,
            'approval_status' => 'Pending',
        ]);
        $headers = ['X-Project-ID' => (string) $team->id];

        Sanctum::actingAs($owner);
        $this->patchJson('/api/tasks/'.$task->id.'/approve', [
            'approval_status' => 'Approved',
        ], $headers)->assertOk()
            ->assertJsonPath('data.approval_status', 'Pending');
        $this->assertDatabaseHas('tasks', [
            'id' => $task->id,
            'owner_approved_by' => $owner->id,
            'division_approved_by' => null,
        ]);

        Sanctum::actingAs($divisionLead);
        $this->patchJson('/api/tasks/'.$task->id.'/approve', [
            'approval_status' => 'Approved',
        ], $headers)->assertOk()
            ->assertJsonPath('data.approval_status', 'Approved');

        $task->refresh()->update([
            'status' => 'Done',
            'approval_status' => 'Pending',
            'owner_approved_by' => null,
            'division_approved_by' => null,
        ]);
        $this->assertDatabaseHas('tasks', [
            'id' => $task->id,
            'status' => 'Done',
            'approval_status' => 'Pending',
        ]);
        Sanctum::actingAs($owner);
        $this->patchJson('/api/tasks/'.$task->id.'/approve', [
            'approval_status' => 'Rejected',
        ], $headers)->assertOk()
            ->assertJsonPath('data.status', 'On Progress')
            ->assertJsonPath('data.approval_status', 'Rejected');
        $this->assertDatabaseHas('tasks', [
            'id' => $task->id,
            'status' => 'On Progress',
            'owner_approved_by' => null,
            'division_approved_by' => null,
        ]);
    }
}
