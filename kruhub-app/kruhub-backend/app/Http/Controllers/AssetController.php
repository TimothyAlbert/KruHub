<?php

namespace App\Http\Controllers;

use App\Models\Asset;
use App\Models\Team;
use App\Models\Task;
use App\Models\User;
use App\Notifications\KruhubNotification;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;

class AssetController extends Controller
{
    public function index(Request $request)
    {
        $teamId = $request->header('X-Project-ID');

        if (!$teamId) {
            return response()->json([]);
        }

        $team = Team::findOrFail($teamId);
        $this->authorizeProjectAccess($team, $request->user());
        $query = Asset::where('team_id', $teamId);

        if (!$this->canManageProject($team, $request->user())) {
            $visibleDivisions = array_values(array_unique(array_filter([
                $team->getUserDivision($request->user()),
                'General',
            ])));
            $query->whereIn('division', $visibleDivisions);
        }

        if ($request->filled('division')) {
            $query->where('division', $request->division);
        }

        if ($request->filled('status')) {
            $query->where('status', $request->status);
        }

        if ($request->filled('approval_status')) {
            $query->where('approval_status', $request->approval_status);
        }

        if ($request->filled('search')) {
            $search = trim((string) $request->search);
            $query->where(function ($query) use ($search) {
                $query->where('name', 'like', '%' . $search . '%')
                    ->orWhere('category', 'like', '%' . $search . '%')
                    ->orWhere('location', 'like', '%' . $search . '%')
                    ->orWhere('division', 'like', '%' . $search . '%');
            });
        }

        return response()->json($query->with(['task', 'approver'])->latest()->get());
    }

    public function store(Request $request)
    {
        $teamId = $request->header('X-Project-ID');

        if (!$teamId) {
            return response()->json(['message' => 'Silakan pilih project terlebih dahulu.'], 400);
        }

        $team = Team::findOrFail($teamId);
        $this->authorizeProjectAccess($team, $request->user());
        $requestedDivision = trim((string) ($request->division ?? $team->getUserDivision($request->user()) ?? 'General'));
        $requestedDivision = $requestedDivision !== '' ? $requestedDivision : 'General';
        $isOwnerOrLead = $this->canManageProject($team, $request->user())
            || $team->canManageDivision($request->user(), $requestedDivision);

        if (!$isOwnerOrLead) {
            return response()->json(['message' => 'Anda tidak memiliki izin menambahkan asset untuk divisi ini.'], 403);
        }

        $validated = $request->validate([
            'name' => 'required|string|max:255',
            'category' => 'required|string',
            'division' => 'nullable|string',
            'location' => 'required|string',
            'status' => 'nullable|in:Available,In Use,Maintenance',
            'approval_status' => 'prohibited',
            'related_task_id' => 'nullable|exists:tasks,id',
            'description' => 'nullable|string',
            'photo_url' => 'nullable|string|max:5000000',
        ]);

        if (!empty($validated['related_task_id']) &&
            !Task::where('team_id', $team->id)->whereKey($validated['related_task_id'])->exists()) {
            return response()->json(['message' => 'Task terkait harus berasal dari project yang sama.'], 422);
        }

        $asset = Asset::create([
            'team_id' => $teamId,
            'name' => $validated['name'],
            'category' => $validated['category'],
            'division' => $validated['division'] ?? $requestedDivision,
            'location' => $validated['location'],
            'status' => $validated['status'] ?? 'Available',
            'approval_status' => 'Pending',
            'related_task_id' => $validated['related_task_id'] ?? null,
            'description' => $validated['description'] ?? null,
            'photo_url' => $validated['photo_url'] ?? null,
            'created_by' => $request->user()->id,
        ]);

        $team->members()
            ->wherePivotIn('role', ['owner', 'project_lead'])
            ->get()
            ->each(fn ($manager) => $manager->notify(new KruhubNotification(
                'Asset menunggu persetujuan',
                "{$asset->name} ditambahkan dan menunggu review.",
                'asset_review',
                ['team_id' => $team->id, 'asset_id' => $asset->id],
            )));

        return response()->json([
            'message' => 'Aset berhasil ditambahkan.',
            'data' => $asset->load(['task', 'approver'])
        ], 201);
    }

    public function show(Request $request, $id)
    {
        $teamId = $request->header('X-Project-ID');
        $team = Team::findOrFail($teamId);
        $this->authorizeProjectAccess($team, $request->user());
        $asset = Asset::where('team_id', $teamId)->with(['task', 'approver'])->findOrFail($id);
        $this->authorizeDivisionAccess($team, $request->user(), $asset->division);

        return response()->json($asset);
    }

    public function update(Request $request, $id)
    {
        $teamId = $request->header('X-Project-ID');
        $team = Team::findOrFail($teamId);
        $this->authorizeProjectAccess($team, $request->user());
        $asset = Asset::where('team_id', $teamId)->findOrFail($id);
        $userDivision = $team->getUserDivision($request->user());

        if (!$this->canManageProject($team, $request->user()) && $userDivision !== $asset->division) {
            return response()->json(['message' => 'Anda tidak memiliki izin mengubah asset ini.'], 403);
        }

        $validated = $request->validate([
            'name' => 'sometimes|string|max:255',
            'category' => 'sometimes|string',
            'division' => 'sometimes|string',
            'location' => 'sometimes|string',
            'status' => 'sometimes|in:Available,In Use,Maintenance',
            'approval_status' => 'prohibited',
            'related_task_id' => 'sometimes|nullable|exists:tasks,id',
            'description' => 'sometimes|nullable|string',
            'photo_url' => 'sometimes|nullable|string|max:5000000',
        ]);

        if (!$this->canManageProject($team, $request->user()) &&
            array_key_exists('division', $validated)) {
            return response()->json(['message' => 'Hanya owner atau project lead yang dapat memindahkan asset antar divisi.'], 403);
        }

        if (!empty($validated['related_task_id']) &&
            !Task::where('team_id', $team->id)->whereKey($validated['related_task_id'])->exists()) {
            return response()->json(['message' => 'Task terkait harus berasal dari project yang sama.'], 422);
        }

        $asset->update($validated);

        return response()->json([
            'message' => 'Aset berhasil diperbarui.',
            'data' => $asset->fresh(['task', 'approver'])
        ]);
    }

    public function destroy(Request $request, $id)
    {
        $teamId = $request->header('X-Project-ID');
        $team = Team::findOrFail($teamId);
        $this->authorizeProjectAccess($team, $request->user());
        $asset = Asset::where('team_id', $teamId)->findOrFail($id);

        if (!$this->canManageProject($team, $request->user()) &&
            !$team->canManageDivision($request->user(), $asset->division)) {
            return response()->json(['message' => 'Anda tidak memiliki izin menghapus asset ini.'], 403);
        }

        $asset->delete();

        return response()->json(['message' => 'Aset berhasil dihapus.']);
    }

    public function approve(Request $request, $id)
    {
        $teamId = $request->header('X-Project-ID');
        $team = Team::findOrFail($teamId);
        $this->authorizeProjectAccess($team, $request->user());
        $asset = Asset::where('team_id', $teamId)->findOrFail($id);
        $user = $request->user();

        if (!$this->canManageProject($team, $user) && !$team->canManageDivision($user, $asset->division)) {
            return response()->json(['message' => 'Hanya owner, project lead, atau lead divisi terkait yang bisa menyetujui asset.'], 403);
        }

        $validated = $request->validate([
            'approval_status' => 'required|in:Approved,Rejected',
        ]);

        $asset->update([
            'approval_status' => $validated['approval_status'],
            'approved_by' => $user->id,
        ]);

        if ($asset->created_by && (int) $asset->created_by !== (int) $user->id) {
            $asset->creator?->notify(new KruhubNotification(
                'Pembaruan persetujuan asset',
                "Asset {$asset->name} {$validated['approval_status']}.",
                'asset_approval',
                ['team_id' => $team->id, 'asset_id' => $asset->id],
            ));
        }

        return response()->json([
            'message' => 'Status approval asset berhasil diperbarui.',
            'data' => $asset->fresh(['approver'])
        ]);
    }

    private function authorizeProjectAccess(Team $team, User $user): void
    {
        if (!$team->canAccessProject($user)) {
            abort(403, 'Anda tidak memiliki akses ke project ini.');
        }
    }

    private function authorizeDivisionAccess(Team $team, User $user, ?string $division): void
    {
        if ($this->canManageProject($team, $user)) {
            return;
        }

        $division = $division ?? 'General';
        $userDivision = $team->getUserDivision($user);
        if ($division !== 'General' && $division !== $userDivision) {
            abort(403, 'Anda tidak memiliki akses ke asset divisi ini.');
        }
    }

    private function canManageProject(Team $team, User $user): bool
    {
        return strtolower((string) $user->role) === 'admin'
            || $team->canManageMembers($user);
    }
}