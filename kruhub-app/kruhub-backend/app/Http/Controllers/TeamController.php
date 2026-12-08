<?php

namespace App\Http\Controllers;

use App\Models\Team;
use App\Models\TeamJoinRequest;
use App\Models\User;
use App\Models\PlatformSetting;
use App\Notifications\KruhubNotification;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class TeamController extends Controller
{
    public function show(Request $request, ?Team $team = null)
    {
        $teamId = $request->header('X-Project-ID') ?? $request->query('team_id') ?? $request->query('project_id');

        if (!$teamId && $team) {
            $teamId = $team->id;
        }

        $team = $team ?? Team::with(['owner', 'members', 'divisions'])->find($teamId);

        if (!$team) {
            return response()->json(['message' => 'Project tidak ditemukan.'], 404);
        }

        $user = $request->user();
        if (!$team->canAccessProject($user)) {
            return response()->json(['message' => 'Anda tidak memiliki akses ke project ini.'], 403);
        }

        return response()->json($team->load(['owner', 'members', 'divisions']));
    }

    public function update(Request $request, ?Team $team = null)
    {
        $teamId = $request->header('X-Project-ID') ?? $request->query('team_id') ?? $request->query('project_id');

        if (!$teamId && $team) {
            $teamId = $team->id;
        }

        $team = $team ?? Team::find($teamId);

        if (!$team) {
            return response()->json(['message' => 'Project tidak ditemukan.'], 404);
        }

        $currentUser = $request->user();
        if (!$team->canManageMembers($currentUser)) {
            return response()->json(['message' => 'Anda tidak memiliki izin mengubah setting project.'], 403);
        }

        $validated = $request->validate([
            'name' => 'sometimes|string|max:255',
            'team_code' => 'sometimes|string|max:50|unique:teams,team_code,' . $team->id,
            'description' => 'sometimes|nullable|string',
            'project_type' => 'sometimes|nullable|string|max:255',
            'project_status' => 'sometimes|nullable|string|max:255',
            'client_name' => 'sometimes|nullable|string|max:255',
            'budget' => 'sometimes|nullable|string|max:255',
            'start_date' => 'sometimes|nullable|date',
            'end_date' => 'sometimes|nullable|date|after_or_equal:start_date',
            'location' => 'sometimes|nullable|string|max:255',
            'objective' => 'sometimes|nullable|string',
            'scope' => 'sometimes|nullable|string',
            'new_divisions' => 'sometimes|array|max:30',
            'new_divisions.*' => 'required|string|max:255|distinct',
        ]);

        $newDivisions = $validated['new_divisions'] ?? [];
        unset($validated['new_divisions']);

        DB::transaction(function () use ($team, $validated, $newDivisions) {
            $team->fill($validated);
            $team->save();

            $existingNames = $team->divisions()
                ->pluck('name')
                ->map(fn (string $name) => Str::lower(trim($name)))
                ->all();

            foreach ($newDivisions as $divisionName) {
                $divisionName = trim($divisionName);
                $normalizedName = Str::lower($divisionName);
                if (in_array($normalizedName, $existingNames, true)) {
                    continue;
                }

                $slugBase = Str::slug($divisionName) ?: 'division';
                $slug = $slugBase;
                $suffix = 2;
                while ($team->divisions()->where('slug', $slug)->exists()) {
                    $slug = $slugBase . '-' . $suffix;
                    $suffix++;
                }

                $team->divisions()->create([
                    'name' => $divisionName,
                    'slug' => $slug,
                ]);
                $existingNames[] = $normalizedName;
            }
        });

        return response()->json([
            'message' => 'Setting project berhasil diperbarui.',
            'data' => $team->fresh(['owner', 'members', 'divisions']),
        ]);
    }

    public function store(Request $request)
    {
        $validated = $request->validate([
                'name' => 'required|string|max:255',
                'team_code' => 'nullable|string|max:50|unique:teams,team_code',
                'description' => 'nullable|string',
                'project_type' => 'nullable|string|max:255',
                'project_status' => 'nullable|string|max:255',
                'client_name' => 'nullable|string|max:255',
                'budget' => 'nullable|string|max:255',
                'start_date' => 'nullable|date',
                'end_date' => 'nullable|date|after_or_equal:start_date',
                'location' => 'nullable|string|max:255',
                'objective' => 'nullable|string',
                'scope' => 'nullable|string',
                'divisions' => 'nullable|array',
                'divisions.*' => 'required|string|max:255|distinct',
        ]);

        $teamCode = $request->team_code ?: Team::generateUniqueTeamCode();

        $team = DB::transaction(function () use ($validated, $request, $teamCode) {
            $team = Team::create([
                'name' => $validated['name'],
                'team_code' => $teamCode,
                'description' => $validated['description'] ?? null,
                'project_type' => $validated['project_type'] ?? null,
                'project_status' => $validated['project_status'] ?? 'Planning',
                'client_name' => $validated['client_name'] ?? null,
                'budget' => $validated['budget'] ?? null,
                'start_date' => $validated['start_date'] ?? null,
                'end_date' => $validated['end_date'] ?? null,
                'location' => $validated['location'] ?? null,
                'objective' => $validated['objective'] ?? null,
                'scope' => $validated['scope'] ?? null,
                'owner_id' => $request->user()->id,
            ]);

            $team->members()->attach($request->user()->id, ['role' => 'owner']);
            $divisionNames = $validated['divisions'] ?? [];
            if ($divisionNames === []) {
                $divisionNames = ['General'];
            }
            foreach ($divisionNames as $divisionName) {
                $team->divisions()->create([
                    'name' => trim($divisionName),
                    'slug' => Str::slug($divisionName),
                ]);
            }

            return $team;
        });

        return response()->json([
            'message' => 'Project berhasil dibuat dan Anda otomatis menjadi Owner!',
            'data' => $team->load('members', 'owner', 'divisions')
        ], 201);
    }

    public function userTeams(Request $request)
    {
        return response()->json($request->user()->teams()->with('owner')->get());
    }

    public function join(Request $request)
    {
        $validated = $request->validate([
            'team_code' => 'required|string',
            'division' => 'prohibited',
            'role' => 'prohibited',
        ]);

        $team = Team::where('team_code', $validated['team_code'])->first();
        if (!$team) {
            return response()->json(['message' => 'Kode project tidak ditemukan'], 404);
        }

        $user = $request->user();
        if ($team->members()->where('users.id', $user->id)->exists()) {
            return response()->json(['message' => 'Anda sudah bergabung di project ini'], 409);
        }

        $existingRequest = TeamJoinRequest::where('team_id', $team->id)
            ->where('user_id', $user->id)
            ->where('status', 'pending')
            ->first();
        if ($existingRequest) {
            return response()->json([
                'message' => 'Permintaan bergabung Anda sedang menunggu persetujuan.',
                'status' => 'pending',
            ], 202);
        }

        if (!PlatformSetting::valueFor('require_join_approval', true)) {
            DB::transaction(function () use ($team, $user) {
                $divisionId = $team->divisions()->orderBy('id')->value('id')
                    ?? $this->divisionIdFor($team, null);
                $user->teams()->attach($team->id, [
                    'role' => 'member',
                    'division_role' => 'member',
                    'division_id' => $divisionId,
                ]);
            });

            return response()->json([
                'message' => 'Berhasil bergabung ke project!',
                'status' => 'approved',
                'data' => $team,
            ]);
        }

        $joinRequest = TeamJoinRequest::create([
            'team_id' => $team->id,
            'user_id' => $user->id,
            'requested_division' => null,
        ]);

        $team->members()
            ->wherePivotIn('role', ['owner', 'project_lead'])
            ->get()
            ->each(fn (User $manager) => $manager->notify(new KruhubNotification(
                'Permintaan bergabung',
                "{$user->name} meminta bergabung ke {$team->name}.",
                'team_join_request',
                ['team_id' => $team->id, 'request_id' => $joinRequest->id],
            )));

        return response()->json([
            'message' => 'Permintaan bergabung berhasil dikirim dan menunggu persetujuan.',
            'status' => 'pending',
            'data' => $joinRequest,
        ], 202);
    }

    public function joinRequests(Request $request)
    {
        $team = $this->activeTeam($request);
        if (!$team->canManageMembers($request->user())) {
            return response()->json(['message' => 'Anda tidak memiliki izin melihat permintaan bergabung.'], 403);
        }

        return response()->json($team->joinRequests()
            ->where('status', 'pending')
            ->with('user:id,name,email,position')
            ->latest()
            ->get());
    }

    public function reviewJoinRequest(Request $request, int $requestId)
    {
        $team = $this->activeTeam($request);
        if (!$team->canManageMembers($request->user())) {
            return response()->json(['message' => 'Anda tidak memiliki izin meninjau permintaan bergabung.'], 403);
        }

        $validated = $request->validate([
            'decision' => 'required|in:approved,rejected',
            'division_id' => 'required_if:decision,approved|nullable|integer|exists:divisions,id',
        ]);
        if ($validated['decision'] === 'approved' &&
            !$team->divisions()->whereKey($validated['division_id'])->exists()) {
            return response()->json(['message' => 'Pilih divisi dari project ini sebelum menyetujui anggota.'], 422);
        }

        $joinRequest = $team->joinRequests()->whereKey($requestId)->firstOrFail();
        if ($joinRequest->status !== 'pending') {
            return response()->json(['message' => 'Permintaan ini sudah ditinjau.'], 409);
        }

        DB::transaction(function () use ($joinRequest, $team, $request, $validated) {
            $joinRequest->update([
                'status' => $validated['decision'],
                'reviewed_by' => $request->user()->id,
                'reviewed_at' => now(),
            ]);

            if ($validated['decision'] === 'approved' &&
                !$team->members()->where('users.id', $joinRequest->user_id)->exists()) {
                $joinRequest->user->teams()->attach($team->id, [
                    'role' => 'member',
                    'division_role' => 'member',
                    'division_id' => $validated['division_id'],
                ]);
            }

            $joinRequest->user->notify(new KruhubNotification(
                $validated['decision'] === 'approved' ? 'Permintaan disetujui' : 'Permintaan ditolak',
                $validated['decision'] === 'approved'
                    ? "Permintaan Anda untuk bergabung ke {$team->name} disetujui."
                    : "Permintaan Anda untuk bergabung ke {$team->name} ditolak.",
                'team_join_review',
                ['team_id' => $team->id, 'status' => $validated['decision']],
            ));
        });

        return response()->json([
            'message' => $validated['decision'] === 'approved'
                ? 'Permintaan bergabung disetujui.'
                : 'Permintaan bergabung ditolak.',
        ]);
    }

    private function activeTeam(Request $request): Team
    {
        $teamId = $request->header('X-Project-ID') ?? $request->query('team_id');
        return Team::findOrFail($teamId);
    }

    private function divisionIdFor(Team $team, ?string $divisionName): int
    {
        $divisionName = blank($divisionName) ? 'General' : trim($divisionName);

        $division = $team->divisions()->firstOrCreate(
            ['name' => $divisionName],
            ['slug' => Str::slug($divisionName)],
        );

        return $division->id;
    }

    public function members(Request $request)
    {
        $teamId = $request->header('X-Project-ID');

        if (!$teamId) {
            return response()->json([]);
        }

        $team = Team::with('members')->find($teamId);

        if (!$team) {
            return response()->json(['message' => 'Project tidak ditemukan.'], 404);
        }

        $currentUser = $request->user();
        if (!$team->canAccessProject($currentUser)) {
            return response()->json(['message' => 'Anda tidak memiliki akses ke project ini.'], 403);
        }
        $members = $team->members;

        if ($request->filled('division')) {
            $members = $members->filter(function (User $user) use ($request) {
                $pivotDivisionId = $user->pivot?->division_id;
                $divisionName = $pivotDivisionId ? \App\Models\Division::find($pivotDivisionId)?->name : 'General';
                return strtolower((string) $divisionName) === strtolower(trim((string) $request->division));
            })->values();
        }

        if ($request->filled('role')) {
            $members = $members->filter(function (User $user) use ($request) {
                $role = strtolower(trim((string) $request->role));
                if ($role === 'division_lead' || $role === 'division_member') {
                    $divisionRole = $role === 'division_member' ? 'member' : $role;
                    return ($user->pivot?->division_role ?? null) === $divisionRole;
                }

                if ($role === 'member') {
                    return ($user->pivot?->role ?? null) === 'member'
                        && ($user->pivot?->division_role ?? null) === 'member';
                }

                return strtolower((string) ($user->pivot?->role ?? 'member')) === $role;
            })->values();
        }

        if ($request->filled('search')) {
            $search = strtolower(trim((string) $request->search));
            $members = $members->filter(function (User $user) use ($search) {
                $fullText = strtolower((string) ($user->name ?? '') . ' ' . (string) ($user->email ?? '') . ' ' . (string) ($user->position ?? ''));
                return str_contains($fullText, $search);
            })->values();
        }

        return response()->json($members->map(function (User $user) use ($team, $currentUser) {
            $pivotDivision = $user->pivot?->division_id ? \App\Models\Division::find($user->pivot->division_id) : null;
            $canManageThisMember = $team->canManageProjectMember($currentUser, $user);

            return [
                'id' => $user->id,
                'name' => $user->name,
                'email' => $user->email,
                'division' => $pivotDivision?->name ?? 'General',
                'division_id' => $user->pivot?->division_id,
                'role' => $user->pivot->role ?? 'member',
                'division_role' => $user->pivot->division_role,
                'position' => $user->position,
                'phone' => $user->phone,
                'can_manage_members' => $team->canManageMembers($user),
                'can_manage_this_member' => $canManageThisMember,
                'can_delete_member' => $canManageThisMember && (int) $currentUser->id !== (int) $user->id,
            ];
        }));
    }

    public function locationCheckpoints(Request $request)
    {
        $team = Team::findOrFail($request->header('X-Project-ID'));
        $currentUser = $request->user();
        $membership = $team->members()
            ->where('users.id', $currentUser->id)
            ->first();

        if (!$membership) {
            return response()->json(['message' => 'Anda bukan anggota project ini.'], 403);
        }

        $query = DB::table('team_location_checkpoints')
            ->join('users', 'users.id', '=', 'team_location_checkpoints.user_id')
            ->join('team_user', function ($join) use ($team) {
                $join->on('team_user.user_id', '=', 'team_location_checkpoints.user_id')
                    ->where('team_user.team_id', '=', $team->id);
            })
            ->leftJoin('divisions', 'divisions.id', '=', 'team_location_checkpoints.division_id')
            ->where('team_location_checkpoints.team_id', $team->id);

        if (!$team->canManageMembers($currentUser)) {
            if (($membership->pivot->division_role ?? null) === 'division_lead' &&
                $membership->pivot->division_id !== null) {
                $query->where('team_user.division_id', $membership->pivot->division_id)
                    ->where(
                        'team_location_checkpoints.division_id',
                        $membership->pivot->division_id,
                    );
            } else {
                $query->where('team_location_checkpoints.user_id', $currentUser->id);
            }
        }

        return response()->json($query
            ->select([
                'team_location_checkpoints.user_id',
                'users.name',
                'divisions.name as division',
                'team_location_checkpoints.latitude',
                'team_location_checkpoints.longitude',
                'team_location_checkpoints.recorded_at',
            ])
            ->orderByDesc('team_location_checkpoints.recorded_at')
            ->get());
    }

    public function storeLocationCheckpoint(Request $request)
    {
        $team = Team::findOrFail($request->header('X-Project-ID'));
        $currentUser = $request->user();
        $membership = $team->members()
            ->where('users.id', $currentUser->id)
            ->first();

        if (!$membership) {
            return response()->json(['message' => 'Anda bukan anggota project ini.'], 403);
        }

        if (($currentUser->preferences['location_tracking'] ?? false) !== true) {
            return response()->json([
                'message' => 'Izinkan berbagi lokasi project melalui pengaturan profil terlebih dahulu.',
            ], 403);
        }

        $validated = $request->validate([
            'latitude' => 'required|numeric|between:-90,90',
            'longitude' => 'required|numeric|between:-180,180',
        ]);
        $now = now();
        $existingCheckpoint = DB::table('team_location_checkpoints')
            ->where('team_id', $team->id)
            ->where('user_id', $currentUser->id)
            ->first(['created_at']);

        DB::table('team_location_checkpoints')->updateOrInsert(
            [
                'team_id' => $team->id,
                'user_id' => $currentUser->id,
            ],
            [
                'division_id' => $membership->pivot->division_id,
                'latitude' => $validated['latitude'],
                'longitude' => $validated['longitude'],
                'recorded_at' => $now,
                'created_at' => $existingCheckpoint?->created_at ?? $now,
                'updated_at' => $now,
            ],
        );

        $checkpoint = DB::table('team_location_checkpoints')
            ->join('users', 'users.id', '=', 'team_location_checkpoints.user_id')
            ->leftJoin('divisions', 'divisions.id', '=', 'team_location_checkpoints.division_id')
            ->where('team_location_checkpoints.team_id', $team->id)
            ->where('team_location_checkpoints.user_id', $currentUser->id)
            ->first([
                'team_location_checkpoints.user_id',
                'users.name',
                'divisions.name as division',
                'team_location_checkpoints.latitude',
                'team_location_checkpoints.longitude',
                'team_location_checkpoints.recorded_at',
            ]);

        return response()->json([
            'message' => 'Checkpoint lokasi berhasil dibagikan.',
            'data' => $checkpoint,
        ]);
    }

    public function deleteLocationCheckpoint(Request $request)
    {
        $team = Team::findOrFail($request->header('X-Project-ID'));
        $currentUser = $request->user();
        $isMember = $team->members()
            ->where('users.id', $currentUser->id)
            ->exists();

        if (!$isMember) {
            return response()->json(['message' => 'Anda bukan anggota project ini.'], 403);
        }

        DB::table('team_location_checkpoints')
            ->where('team_id', $team->id)
            ->where('user_id', $currentUser->id)
            ->delete();

        return response()->json(['message' => 'Checkpoint lokasi Anda telah dihapus.']);
    }

    public function updateMember(Request $request, $userId)
    {
        $teamId = $request->header('X-Project-ID');
        $team = Team::findOrFail($teamId);
        $currentUser = $request->user();
        $member = $team->members()->where('users.id', $userId)->firstOrFail();

        if (!$team->canManageMembers($currentUser) && !$team->canManageProjectMember($currentUser, $member)) {
            return response()->json(['message' => 'Anda tidak memiliki izin untuk mengelola anggota project'], 403);
        }

        $validated = $request->validate([
            'role' => 'sometimes|in:owner,project_lead,member',
            'division_role' => 'sometimes|in:member,division_lead',
            'division' => 'sometimes|string|max:255',
            'division_id' => 'sometimes|nullable|exists:divisions,id',
            'position' => 'sometimes|nullable|string|max:255',
        ]);

        if (!$team->canManageMembers($currentUser) &&
            (array_key_exists('role', $validated) ||
                array_key_exists('division_role', $validated) ||
                array_key_exists('division', $validated) ||
                array_key_exists('division_id', $validated))) {
            return response()->json([
                'message' => 'Kepala divisi hanya dapat memperbarui posisi anggota divisinya.',
            ], 403);
        }

        if (array_key_exists('role', $validated) &&
            (($team->isOwner($member) && $validated['role'] !== 'owner') ||
                ($validated['role'] === 'owner' &&
                    (!$team->isOwner($currentUser) || (int) $member->id !== (int) $currentUser->id)))) {
            return response()->json([
                'message' => 'Role owner hanya dapat dipertahankan oleh owner project dan tidak dapat dipindahkan dari endpoint ini.',
            ], 403);
        }

        $actorDivisionId = $team->members()->where('users.id', $currentUser->id)->first()?->pivot?->division_id;
        if (!$team->canManageMembers($currentUser) && $actorDivisionId !== null) {
            $targetDivisionId = $member->pivot?->division_id;
            if ($actorDivisionId !== $targetDivisionId) {
                return response()->json(['message' => 'Kepala divisi hanya dapat mengelola anggota divisinya sendiri.'], 403);
            }
        }

        $projectRole = $validated['role'] ?? $member->pivot->role;
        $divisionRole = $validated['division_role'] ?? $member->pivot->division_role;
        $pivotDivisionId = array_key_exists('division_id', $validated)
            ? $validated['division_id']
            : $member->pivot->division_id;

        if (array_key_exists('division', $validated) && !blank($validated['division'])) {
            $division = $team->divisions()->firstOrCreate(
                ['name' => trim((string) $validated['division'])],
                ['slug' => Str::slug((string) $validated['division'])],
            );
            $pivotDivisionId = $division->id;
        }

        if (in_array($projectRole, ['owner', 'project_lead'], true)) {
            if (array_key_exists('division_role', $validated) &&
                $validated['division_role'] !== null) {
                return response()->json([
                    'message' => 'Owner dan project lead tidak memiliki role divisi.',
                ], 422);
            }
            $divisionRole = null;
        } else {
            if ($pivotDivisionId === null) {
                return response()->json([
                    'message' => 'Tetapkan anggota ke satu divisi sebelum menentukan role divisinya.',
                ], 422);
            }

            if ($divisionRole === null) {
                $divisionRole = 'member';
            }
        }

        if ($pivotDivisionId !== null &&
            !$team->divisions()->whereKey($pivotDivisionId)->exists()) {
            return response()->json([
                'message' => 'Divisi harus berasal dari project yang sama.',
            ], 422);
        }

        return DB::transaction(function () use (
            $team,
            $member,
            $projectRole,
            $divisionRole,
            $pivotDivisionId,
            $validated
        ) {
            if ($divisionRole === 'division_lead') {
                $division = $team->divisions()
                    ->whereKey($pivotDivisionId)
                    ->lockForUpdate()
                    ->first();

                $existingLead = DB::table('team_user')
                    ->where('team_id', $team->id)
                    ->where('division_id', $pivotDivisionId)
                    ->where('division_role', 'division_lead')
                    ->where('user_id', '!=', $member->id)
                    ->exists();

                if (!$division || $existingLead) {
                    return response()->json([
                        'message' => 'Divisi ini sudah memiliki kepala divisi.',
                    ], 409);
                }
            }

            if (array_key_exists('position', $validated)) {
                $member->position = $validated['position'];
                $member->save();
            }

            if ($member->pivot->division_id !== $pivotDivisionId ||
                $member->pivot->role !== $projectRole ||
                $member->pivot->division_role !== $divisionRole) {
                DB::table('team_location_checkpoints')
                    ->where('team_id', $team->id)
                    ->where('user_id', $member->id)
                    ->delete();
            }

            $team->members()->updateExistingPivot($member->id, [
                'role' => $projectRole,
                'division_role' => $divisionRole,
                'division_id' => $pivotDivisionId,
            ]);

            return response()->json([
                'message' => 'Anggota project berhasil diperbarui.',
                'data' => $member,
            ]);
        });
    }

    public function removeMember(Request $request, $userId)
    {
        $teamId = $request->header('X-Project-ID');
        $team = Team::findOrFail($teamId);
        $member = $team->members()->where('users.id', $userId)->firstOrFail();
        $currentUser = $request->user();

        if (!$team->canManageMembers($currentUser) && !$team->canManageProjectMember($currentUser, $member)) {
            return response()->json(['message' => 'Anda tidak memiliki izin untuk menghapus anggota project'], 403);
        }

        if ((int) $currentUser->id === (int) $userId) {
            return response()->json(['message' => 'Anda tidak dapat menghapus diri sendiri dari project'], 422);
        }

        DB::table('team_location_checkpoints')
            ->where('team_id', $team->id)
            ->where('user_id', $userId)
            ->delete();
        $team->members()->detach($userId);

        return response()->json(['message' => 'Anggota project berhasil dihapus.']);
    }
}