<?php

namespace Tests\Feature;

use App\Models\Team;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class AssetPhotoUploadTest extends TestCase
{
    use RefreshDatabase;

    public function test_asset_photo_data_url_larger_than_twenty_kilobytes_is_accepted(): void
    {
        $user = User::factory()->create();
        $team = Team::create([
            'name' => 'Photo Upload Project',
            'team_code' => 'KRU-PHOTO-001',
            'owner_id' => $user->id,
        ]);
        Sanctum::actingAs($user);
        $photoUrl = 'data:image/jpeg;base64,' . str_repeat('A', 100_000);

        $this->withHeader('X-Project-ID', (string) $team->id)
            ->postJson('/api/assets', [
                'name' => 'Camera Photo',
                'category' => 'Camera',
                'location' => 'Studio',
                'photo_url' => $photoUrl,
            ])
            ->assertCreated();

        $this->assertDatabaseHas('assets', [
            'team_id' => $team->id,
            'photo_url' => $photoUrl,
        ]);
    }

    public function test_asset_search_filter_matches_name_category_and_location(): void
    {
        $user = User::factory()->create();
        $team = Team::create([
            'name' => 'Asset Search Project',
            'team_code' => 'KRU-SEARCH-001',
            'owner_id' => $user->id,
        ]);
        Sanctum::actingAs($user);

        foreach ([
            ['name' => 'Cinema Camera', 'category' => 'Camera', 'location' => 'Studio A'],
            ['name' => 'Studio Monitor', 'category' => 'Display', 'location' => 'Control Room'],
        ] as $asset) {
            $this->withHeader('X-Project-ID', (string) $team->id)
                ->postJson('/api/assets', $asset)
                ->assertCreated();
        }

        $this->withHeader('X-Project-ID', (string) $team->id)
            ->getJson('/api/assets?search=Camera')
            ->assertOk()
            ->assertJsonCount(1)
            ->assertJsonPath('0.name', 'Cinema Camera');
    }
}
