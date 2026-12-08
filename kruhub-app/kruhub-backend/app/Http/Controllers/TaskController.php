<?php

namespace App\Http\Controllers;

use App\Models\Task;
use App\Models\Team;
use App\Models\User;
use App\Notifications\KruhubNotification;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\ValidationException;

class TaskController extends Controller
{
    public function index(Request $request)
    {
        $teamId = $request->header('X-Project-ID');

        if (!$teamId) {
            return response()->json([]);
        }

        $team = Team::findOrFail($teamId);
        $user = $request->user();
        $this->authorizeProjectAccess($team, $user);
        $query = Task::with([
            'creator',
            'assignee',
            'approver',
            'divisionApprover',
            'ownerApprover',
        ])->where('team_id', $teamId);

        if (!$this->canManageProject($team, $user)) {
            $userDivision = $team->getUserDivision($user);
            $visibleDivisions = array_values(array_unique(array_filter([
                $userDivision,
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
            $query->where(function ($subQuery) use ($search) {
                $subQuery->where('title', 'like', "%{$search}%")
                    ->orWhere('division', 'like', "%{$search}%")
                    ->orWhere('status', 'like', "%{$search}%");
            });
        }

        if ($request->filled('assignee_id')) {
            $query->where('assignee_id', $request->assignee_id);
        }

        return response()->json($query->latest()->get());
    }

    public function store(Request $request)
    {
        $user = $request->user();
        $teamId = $request->header('X-Project-ID');

        if (!$teamId) {
            return response()->json(['message' => 'Silakan pilih project terlebih dahulu.'], 400);
        }

        $team = Team::findOrFail($teamId);
        $this->authorizeProjectAccess($team, $user);
        if (!$team->isOwner($user) && !$team->isDivisionLead($user)) {
            return response()->json(['message' => 'Only the project owner or a division lead can create tasks.'], 403);
        }

        $validated = $request->validate([
            'title' => 'required|string|max:255',
            'division' => 'required|string|max:255',
            'deadline_date' => 'nullable|date',
            'assignee_id' => 'required|integer|exists:users,id',
            'status' => 'prohibited',
            'approval_status' => 'prohibited',
        ]);

        $division = $team->divisions()->where('name', trim($validated['division']))->first();
        if (!$division) {
            throw ValidationException::withMessages([
                'division' => 'Choose a division that belongs to this project.',
            ]);
        }

        if (!$team->isOwner($user) && !$team->isDivisionLead($user, $division->name)) {
            return response()->json(['message' => 'Division leads can only create tasks in their own division.'], 403);
        }

        $assignee = $team->members()
            ->where('users.id', $validated['assignee_id'])
            ->first();
        if (!$assignee) {
            throw ValidationException::withMessages([
                'assignee_id' => 'The assignee must be a member of this project.',
            ]);
        }

        if ($team->getUserDivision($assignee) !== $division->name) {
            throw ValidationException::withMessages([
                'assignee_id' => 'The assignee must belong to the selected division.',
            ]);
        }

        $task = Task::create([
            'team_id' => $teamId,
            'title' => $validated['title'],
            'division' => $division->name,
            'status' => 'Assigned',
            'deadline_date' => $validated['deadline_date'] ?? null,
            'created_by' => $user->id,
            'assignee_id' => $assignee->id,
            'approval_status' => 'Not Submitted',
            'approved_by' => null,
        ]);

        if ((int) $task->assignee->id !== (int) $user->id) {
            $task->assignee->notify(new KruhubNotification(
                'New task assigned',
                "You have been assigned to {$task->title}.",
                'task_assigned',
                ['team_id' => $team->id, 'task_id' => $task->id],
            ));
        }

        return response()->json([
            'message' => 'Task created successfully.',
            'data' => $task->load([
                'creator',
                'assignee',
                'approver',
                'divisionApprover',
                'ownerApprover',
            ])
        ], 201);
    }

    public function show(Request $request, $id)
    {
        $teamId = $request->header('X-Project-ID');
        $team = Team::findOrFail($teamId);
        $this->authorizeProjectAccess($team, $request->user());
        $task = Task::where('team_id', $teamId)->with([
            'creator',
            'assignee',
            'approver',
            'divisionApprover',
            'ownerApprover',
        ])->findOrFail($id);
        $userDivision = $team->getUserDivision($request->user());

        if (!$this->canManageProject($team, $request->user()) &&
            $task->division !== $userDivision && $task->division !== 'General') {
            return response()->json(['message' => 'Anda tidak memiliki akses ke task ini.'], 403);
        }

        return response()->json($task);
    }

    public function update(Request $request, $id)
    {
        $teamId = $request->header('X-Project-ID');
        $team = Team::findOrFail($teamId);
        $this->authorizeProjectAccess($team, $request->user());
        $task = Task::where('team_id', $teamId)->findOrFail($id);
        $user = $request->user();
        $userDivision = $team->getUserDivision($user);
        $isOwner = $team->isOwner($user);
        $isProjectLead = $team->isProjectLead($user);
        $isDivisionLead = $team->isDivisionLead($user, $task->division);
        $isAssignee = (int) $task->assignee_id === (int) $user->id;
        $canManageTask = $isOwner || $isProjectLead || $isDivisionLead;

        if (!$canManageTask && !$isAssignee &&
            $task->division !== $userDivision && $task->division !== 'General') {
            return response()->json(['message' => 'You are not allowed to update this task.'], 403);
        }

        $validated = $request->validate([
            'title' => 'sometimes|string|max:255',
            'division' => 'sometimes|string|max:255',
            'status' => 'sometimes|in:On Progress',
            'deadline_date' => 'nullable|date',
            'assignee_id' => 'sometimes|required|integer|exists:users,id',
            'approval_status' => 'prohibited',
            'submission_note' => 'prohibited',
            'submission_file' => 'prohibited',
        ]);

        if (array_key_exists('division', $validated) && !$isOwner && !$isProjectLead) {
            return response()->json(['message' => 'Only the project owner or project lead can move tasks between divisions.'], 403);
        }

        if (array_key_exists('status', $validated)) {
            if (!$isAssignee) {
                return response()->json(['message' => 'Only the assignee can start this task.'], 403);
            }
            if ($task->status !== 'Assigned' || $validated['status'] !== 'On Progress') {
                return response()->json(['message' => 'Tasks can only move from Assigned to On Progress here.'], 422);
            }
        }

        if (!$canManageTask && array_diff(array_keys($validated), ['status'])) {
            return response()->json(['message' => 'Assignees can only mark assigned tasks as started.'], 403);
        }

        if (array_key_exists('division', $validated)) {
            $targetDivision = $team->divisions()
                ->where('name', trim($validated['division']))
                ->first();
            if (!$targetDivision) {
                throw ValidationException::withMessages([
                    'division' => 'Choose a division that belongs to this project.',
                ]);
            }
            $validated['division'] = $targetDivision->name;
        }

        if (array_key_exists('assignee_id', $validated)) {
            $assignee = $team->members()->where('users.id', $validated['assignee_id'])->first();
            if (!$assignee) {
                throw ValidationException::withMessages([
                    'assignee_id' => 'The assignee must be a member of this project.',
                ]);
            }

            $targetDivision = $validated['division'] ?? $task->division;
            if ($team->getUserDivision($assignee) !== $targetDivision) {
                throw ValidationException::withMessages([
                    'assignee_id' => 'The assignee must belong to the task division.',
                ]);
            }
            if ($isDivisionLead && !$isOwner && !$isProjectLead &&
                !$team->isDivisionLead($user, $targetDivision)) {
                return response()->json(['message' => 'Division leads can only assign members in their own division.'], 403);
            }
        }

        $task->update($validated);

        return response()->json([
            'message' => 'Task updated successfully.',
            'data' => $task->fresh([
                'creator',
                'assignee',
                'approver',
                'divisionApprover',
                'ownerApprover',
            ])
        ]);
    }

    public function submit(Request $request, $id)
    {
        $teamId = $request->header('X-Project-ID');
        $team = Team::findOrFail($teamId);
        $user = $request->user();
        $this->authorizeProjectAccess($team, $user);
        $task = Task::where('team_id', $teamId)->findOrFail($id);

        if ((int) $task->assignee_id !== (int) $user->id) {
            return response()->json(['message' => 'Only the assignee can submit this task.'], 403);
        }
        if ($task->status !== 'On Progress') {
            return response()->json(['message' => 'Only tasks in On Progress can be submitted.'], 422);
        }

        $validated = $request->validate([
            'submission_note' => 'required|string|min:1|max:5000',
            'submission_file' => 'required|file|mimes:pdf,doc,docx,xls,xlsx,ppt,pptx,txt,csv,jpg,jpeg,png|max:10240',
        ]);

        $division = $team->divisions()->where('name', $task->division)->first();
        $hasDivisionLead = $division && $team->members()
            ->wherePivot('division_id', $division->id)
            ->wherePivot('division_role', 'division_lead')
            ->exists();
        if (!$hasDivisionLead) {
            return response()->json([
                'message' => 'Assign a division lead before submitting this task for approval.',
            ], 422);
        }

        $oldPath = $task->submission_file_path;
        $newPath = $validated['submission_file']->store(
            "task-submissions/{$team->id}",
            'local',
        );

        try {
            DB::transaction(function () use ($task, $validated, $newPath) {
                $task->update([
                    'status' => 'Done',
                    'approval_status' => 'Pending',
                    'submission_note' => trim($validated['submission_note']),
                    'submission_file_path' => $newPath,
                    'submission_file_name' => $validated['submission_file']->getClientOriginalName(),
                    'submitted_at' => now(),
                    'division_approved_by' => null,
                    'owner_approved_by' => null,
                    'approved_by' => null,
                ]);
            });
        } catch (\Throwable $error) {
            Storage::disk('local')->delete($newPath);
            throw $error;
        }

        if ($oldPath && $oldPath !== $newPath) {
            Storage::disk('local')->delete($oldPath);
        }

        $divisionLeads = $team->members()
            ->wherePivot('division_id', $division?->id)
            ->wherePivot('division_role', 'division_lead')
            ->get();
        $recipients = collect([$team->owner])
            ->merge($divisionLeads)
            ->filter()
            ->unique('id')
            ->reject(fn (User $recipient) => (int) $recipient->id === (int) $user->id);
        foreach ($recipients as $recipient) {
            $recipient->notify(new KruhubNotification(
                'Task submitted for approval',
                "{$task->title} is ready for review.",
                'task_submitted',
                ['team_id' => $team->id, 'task_id' => $task->id],
            ));
        }

        return response()->json([
            'message' => 'Task submitted for approval.',
            'data' => $task->fresh([
                'creator',
                'assignee',
                'approver',
                'divisionApprover',
                'ownerApprover',
            ]),
        ]);
    }

    public function downloadSubmissionFile(Request $request, $id)
    {
        $teamId = $request->header('X-Project-ID');
        $team = Team::findOrFail($teamId);
        $user = $request->user();
        $this->authorizeProjectAccess($team, $user);
        $task = Task::where('team_id', $teamId)->findOrFail($id);

        $canViewTask = $this->canManageProject($team, $user)
            || (int) $task->assignee_id === (int) $user->id
            || (int) $task->created_by === (int) $user->id
            || $team->canViewDivision($user, $task->division);
        if (!$canViewTask) {
            return response()->json(['message' => 'You are not allowed to access this task file.'], 403);
        }

        if (!$task->submission_file_path ||
            !Storage::disk('local')->exists($task->submission_file_path)) {
            return response()->json(['message' => 'The submitted file is not available.'], 404);
        }

        return Storage::disk('local')->download(
            $task->submission_file_path,
            $task->submission_file_name ?: basename($task->submission_file_path),
        );
    }

    public function destroy(Request $request, $id)
    {
        $teamId = $request->header('X-Project-ID');
        $team = Team::findOrFail($teamId);
        $this->authorizeProjectAccess($team, $request->user());
        $task = Task::where('team_id', $teamId)->findOrFail($id);
        $user = $request->user();

        if (!$this->canManageProject($team, $user) &&
            !$team->canManageDivision($user, $task->division)) {
            return response()->json(['message' => 'You are not allowed to delete this task.'], 403);
        }

        $task->delete();

        return response()->json(['message' => 'Tugas berhasil dihapus.']);
    }

    public function approve(Request $request, $id)
    {
        $teamId = $request->header('X-Project-ID');
        $team = Team::findOrFail($teamId);
        $this->authorizeProjectAccess($team, $request->user());
        $task = Task::where('team_id', $teamId)->findOrFail($id);
        $user = $request->user();

        $isOwner = $team->isOwner($user);
        $isDivisionLead = $team->isDivisionLead($user, $task->division);
        if (!$isOwner && !$isDivisionLead) {
            return response()->json(['message' => 'Only the project owner or the task division lead can approve it.'], 403);
        }

        $validated = $request->validate([
            'approval_status' => 'required|in:Approved,Rejected',
        ]);

        if ($task->status !== 'Done' || $task->approval_status !== 'Pending') {
            return response()->json(['message' => 'Only submitted tasks awaiting approval can be reviewed.'], 422);
        }

        $updates = ['approved_by' => $user->id];
        if ($validated['approval_status'] === 'Rejected') {
            $updates += [
                'status' => 'On Progress',
                'approval_status' => 'Rejected',
                'division_approved_by' => null,
                'owner_approved_by' => null,
            ];
        } else {
            if ($isOwner && !$task->owner_approved_by) {
                $updates['owner_approved_by'] = $user->id;
            }
            if ($isDivisionLead && !$task->division_approved_by) {
                $updates['division_approved_by'] = $user->id;
            }
            if (count($updates) === 1) {
                return response()->json(['message' => 'Your approval has already been recorded.'], 409);
            }

            $ownerApproved = $task->owner_approved_by || isset($updates['owner_approved_by']);
            $divisionApproved = $task->division_approved_by || isset($updates['division_approved_by']);
            $updates['approval_status'] = $ownerApproved && $divisionApproved
                ? 'Approved'
                : 'Pending';
        }

        $task->update($updates);
        $task->load(['creator', 'assignee', 'approver', 'divisionApprover', 'ownerApprover']);

        if ($task->assignee && (int) $task->assignee->id !== (int) $user->id) {
            $statusText = $validated['approval_status'] === 'Rejected'
                ? 'was rejected and returned to On Progress'
                : ($task->approval_status === 'Approved'
                    ? 'was approved by both reviewers'
                    : 'received one approval and is waiting for the other reviewer');
            $task->assignee->notify(new KruhubNotification(
                'Task approval updated',
                "{$task->title} {$statusText}.",
                'task_approval',
                ['team_id' => $team->id, 'task_id' => $task->id],
            ));
        }

        return response()->json([
            'message' => 'Task approval updated successfully.',
            'data' => $task->fresh([
                'creator',
                'assignee',
                'approver',
                'divisionApprover',
                'ownerApprover',
            ])
        ]);
    }

    private function authorizeProjectAccess(Team $team, User $user): void
    {
        if (!$team->canAccessProject($user)) {
            abort(403, 'Anda tidak memiliki akses ke project ini.');
        }
    }

    private function canManageProject(Team $team, User $user): bool
    {
        return strtolower((string) $user->role) === 'admin'
            || $team->canManageMembers($user);
    }
}