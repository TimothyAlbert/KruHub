<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('team_user', function (Blueprint $table) {
            $table->string('division_role')->nullable()->after('division_id');
        });

        DB::table('team_user')
            ->where('role', 'division_lead')
            ->update(['role' => 'member', 'division_role' => 'division_lead']);

        DB::table('team_user')
            ->where('role', 'member')
            ->whereNull('division_role')
            ->update(['division_role' => 'member']);

        $unassignedMembers = DB::table('team_user')
            ->whereIn('role', ['member'])
            ->whereNull('division_id')
            ->get(['id', 'team_id']);

        foreach ($unassignedMembers->groupBy('team_id') as $teamId => $members) {
            $divisionId = DB::table('divisions')
                ->where('team_id', $teamId)
                ->where('name', 'General')
                ->value('id');

            if ($divisionId === null) {
                $divisionId = DB::table('divisions')->insertGetId([
                    'team_id' => $teamId,
                    'name' => 'General',
                    'slug' => 'general',
                    'created_at' => now(),
                    'updated_at' => now(),
                ]);
            }

            DB::table('team_user')
                ->whereIn('id', $members->pluck('id'))
                ->update(['division_id' => $divisionId]);
        }

        $teamsWithoutDivisions = DB::table('teams')
            ->whereNotExists(function ($query) {
                $query->select(DB::raw(1))
                    ->from('divisions')
                    ->whereColumn('divisions.team_id', 'teams.id');
            })
            ->pluck('id');

        foreach ($teamsWithoutDivisions as $teamId) {
            DB::table('divisions')->insert([
                'team_id' => $teamId,
                'name' => 'General',
                'slug' => 'general',
                'created_at' => now(),
                'updated_at' => now(),
            ]);
        }

        $duplicateLeadGroups = DB::table('team_user')
            ->select('team_id', 'division_id')
            ->where('division_role', 'division_lead')
            ->groupBy('team_id', 'division_id')
            ->havingRaw('COUNT(*) > 1')
            ->get();

        foreach ($duplicateLeadGroups as $group) {
            $extraLeadIds = DB::table('team_user')
                ->where('team_id', $group->team_id)
                ->where('division_id', $group->division_id)
                ->where('division_role', 'division_lead')
                ->orderBy('id')
                ->offset(1)
                ->pluck('id');

            DB::table('team_user')
                ->whereIn('id', $extraLeadIds)
                ->update(['division_role' => 'member']);
        }
    }

    public function down(): void
    {
        DB::table('team_user')
            ->where('division_role', 'division_lead')
            ->update(['role' => 'division_lead']);

        Schema::table('team_user', function (Blueprint $table) {
            $table->dropColumn('division_role');
        });
    }
};
