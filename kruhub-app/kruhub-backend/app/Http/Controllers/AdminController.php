<?php

namespace App\Http\Controllers;

use App\Models\PlatformSetting;
use App\Models\Team;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class AdminController extends Controller
{
    public function projects(Request $request)
    {
        $this->ensureAdmin($request);

        return response()->json(Team::query()
            ->with('owner:id,name,email')
            ->withCount(['members', 'divisions'])
            ->latest()
            ->get());
    }

    public function updateProject(Request $request, Team $team)
    {
        $this->ensureAdmin($request);

        $validated = $request->validate([
            'name' => 'sometimes|required|string|max:255',
            'description' => 'sometimes|nullable|string',
            'project_type' => 'sometimes|nullable|string|max:255',
            'project_status' => 'sometimes|nullable|string|max:255',
            'client_name' => 'sometimes|nullable|string|max:255',
            'budget' => 'sometimes|nullable|string|max:255',
            'start_date' => 'sometimes|nullable|date',
            'end_date' => 'sometimes|nullable|date|after_or_equal:start_date',
            'location' => 'sometimes|nullable|string|max:255',
        ]);

        $team->fill($validated)->save();

        return response()->json([
            'message' => 'Project berhasil diperbarui.',
            'data' => $team->fresh()->load('owner:id,name,email')->loadCount(['members', 'divisions']),
        ]);
    }

    public function deleteProject(Request $request, Team $team)
    {
        $this->ensureAdmin($request);
        $team->delete();

        return response()->json(['message' => 'Project berhasil diarsipkan.']);
    }

    public function settings(Request $request)
    {
        $this->ensureAdmin($request);

        return response()->json([
            'allow_registrations' => (bool) PlatformSetting::valueFor('allow_registrations', true),
            'require_join_approval' => (bool) PlatformSetting::valueFor('require_join_approval', true),
        ]);
    }

    public function updateSettings(Request $request)
    {
        $this->ensureAdmin($request);
        $validated = $request->validate([
            'allow_registrations' => 'sometimes|boolean',
            'require_join_approval' => 'sometimes|boolean',
        ]);

        DB::transaction(function () use ($validated, $request) {
            foreach ($validated as $key => $value) {
                PlatformSetting::updateOrCreate(
                    ['key' => $key],
                    ['value' => $value, 'updated_by' => $request->user()->id],
                );
            }
        });

        return $this->settings($request);
    }

    private function ensureAdmin(Request $request): void
    {
        if (strtolower((string) $request->user()->role) !== 'admin') {
            abort(403, 'Akses ditolak. Hanya admin yang dapat melakukan operasi ini.');
        }
    }
}
