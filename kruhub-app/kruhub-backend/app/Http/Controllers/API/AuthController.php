<?php

namespace App\Http\Controllers\API;

use App\Http\Controllers\Controller;
use App\Models\PlatformSetting;
use App\Models\Team;
use App\Models\User;
use App\Models\UserDeviceToken;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Password;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Auth\Notifications\ResetPassword;

class AuthController extends Controller
{
    public function sendPasswordResetLink(Request $request)
    {
        $validated = $request->validate(['email' => 'required|email']);

        ResetPassword::createUrlUsing(function (User $user, string $token) {
            return url('/reset-password/' . $token . '?email=' . urlencode($user->email));
        });

        $status = Password::sendResetLink($validated);

        if ($status === Password::RESET_THROTTLED) {
            return response()->json([
                'message' => 'Permintaan reset terlalu sering. Coba kembali beberapa saat lagi.',
            ], 429);
        }

        return response()->json([
            'message' => 'Jika email terdaftar, instruksi reset password akan dikirim.',
        ]);
    }

    public function resetPassword(Request $request)
    {
        $validated = $request->validate([
            'token' => 'required|string',
            'email' => 'required|email',
            'password' => 'required|string|min:6|confirmed',
        ]);

        $status = Password::reset($validated, function (User $user, string $password) {
            $user->forceFill([
                'password' => Hash::make($password),
                'remember_token' => Str::random(60),
            ])->save();
            $user->tokens()->delete();
        });

        if ($status !== Password::PASSWORD_RESET) {
            return response()->json([
                'message' => 'Token reset tidak valid atau sudah kedaluwarsa.',
            ], 422);
        }

        return response()->json(['message' => 'Password berhasil diubah. Silakan masuk kembali.']);
    }

    // 1. REGISTER
    public function register(Request $request)
    {
        if (!PlatformSetting::valueFor('allow_registrations', true)) {
            return response()->json([
                'message' => 'Pendaftaran akun sedang dinonaktifkan oleh administrator.',
            ], 403);
        }

        $request->validate([
            'name' => 'required|string|max:255',
            'email' => 'required|string|email|max:255|unique:users',
            'password' => 'required|string|min:6',
        ]);

        $user = User::create([
            'name' => $request->name,
            'email' => $request->email,
            'password' => Hash::make($request->password),
        ]);

        return response()->json([
            'message' => 'Registrasi berhasil.',
            'user' => $user
        ], 201);
    }

    // 2. LOGIN (Diperbarui: hapus with('team') yang menyebabkan error 500)
    public function login(Request $request)
    {
        $request->validate([
            'email' => 'required|email',
            'password' => 'required',
        ]);

        $user = User::where('email', $request->email)->first();

        if (!$user || !Hash::check($request->password, $user->password)) {
            return response()->json([
                'message' => 'Email atau password salah.'
            ], 401);
        }

        $token = $user->createToken('auth_token')->plainTextToken;

        $user->role = User::normalizeRole($user->role);

        return response()->json([
            'message' => 'Login berhasil.',
            'access_token' => $token,
            'token' => $token,
            'token_type' => 'Bearer',
            'user' => $this->sanitizeUser($user),
        ]);
    }

    // 3. USER PROFILE
    public function user(Request $request)
    {
        return response()->json($this->sanitizeUser($request->user()));
    }

    public function updateProfile(Request $request)
    {
        $user = $request->user();
        $validated = $request->validate([
            'name' => 'sometimes|required|string|max:255',
            'email' => 'sometimes|required|string|email|max:255|unique:users,email,' . $user->id,
            'position' => 'sometimes|nullable|string|max:255',
            'phone' => 'sometimes|nullable|string|max:255',
            'bio' => 'sometimes|nullable|string|max:1000',
        ]);

        $user->fill($validated)->save();

        return response()->json([
            'message' => 'Profil berhasil diperbarui.',
            'user' => $this->sanitizeUser($user->fresh()),
        ]);
    }

    public function updatePreferences(Request $request)
    {
        $validated = $request->validate([
            'preferences' => 'required|array',
            'preferences.notifications_enabled' => 'sometimes|boolean',
            'preferences.keyboard_safe_mode' => 'sometimes|boolean',
            'preferences.location_tracking' => 'sometimes|boolean',
            'preferences.dark_mode' => 'sometimes|boolean',
            'preferences.language' => 'sometimes|string|in:en,id',
        ]);

        $user = $request->user();
        $user->preferences = array_merge(
            $user->preferences ?? [],
            $validated['preferences'],
        );
        $user->save();

        if (($validated['preferences']['location_tracking'] ?? null) === false) {
            DB::table('team_location_checkpoints')
                ->where('user_id', $user->id)
                ->delete();
        }

        return response()->json([
            'message' => 'Preferensi berhasil disimpan.',
            'preferences' => $user->preferences,
        ]);
    }

    // 3b. LIST ALL USERS (ADMIN ONLY)
    public function allUsers(Request $request)
    {
        $this->ensureAdmin($request);

        $users = User::query()
            ->select('id', 'name', 'email', 'role', 'position', 'phone', 'bio', 'created_at')
            ->orderBy('created_at', 'desc')
            ->get();

        return response()->json($users);
    }

    public function createUser(Request $request)
    {
        $this->ensureAdmin($request);

        $validated = $request->validate([
            'name' => 'required|string|max:255',
            'email' => 'required|string|email|max:255|unique:users,email',
            'password' => 'required|string|min:6',
            'role' => 'required|string|in:admin,user',
            'position' => 'nullable|string|max:255',
            'phone' => 'nullable|string|max:255',
            'bio' => 'nullable|string|max:1000',
        ]);

        $user = User::create([
            'name' => $validated['name'],
            'email' => $validated['email'],
            'password' => Hash::make($validated['password']),
            'role' => $validated['role'],
            'position' => $validated['position'] ?? null,
            'phone' => $validated['phone'] ?? null,
            'bio' => $validated['bio'] ?? null,
        ]);

        return response()->json([
            'message' => 'User berhasil dibuat.',
            'user' => $this->sanitizeUser($user),
        ], 201);
    }

    public function showUser(Request $request, User $user)
    {
        $this->ensureAdmin($request);

        $projects = Team::query()
            ->where(function ($query) use ($user) {
                $query->where('owner_id', $user->id)
                    ->orWhereHas('members', function ($members) use ($user) {
                        $members->where('users.id', $user->id);
                    });
            })
            ->with(['members' => function ($members) use ($user) {
                $members->where('users.id', $user->id);
            }])
            ->orderBy('name')
            ->get(['id', 'name', 'project_status', 'owner_id'])
            ->map(function (Team $team) use ($user) {
                $membership = $team->members->first();

                return [
                    'id' => $team->id,
                    'name' => $team->name,
                    'project_status' => $team->project_status,
                    'role' => (int) $team->owner_id === (int) $user->id
                        ? 'owner'
                        : ($membership?->pivot?->role ?? 'member'),
                ];
            })
            ->values();

        return response()->json(array_merge(
            $this->sanitizeUser($user),
            ['projects' => $projects],
        ));
    }

    public function updateUser(Request $request, User $user)
    {
        $this->ensureAdmin($request);

        $validated = $request->validate([
            'name' => 'sometimes|string|max:255',
            'email' => 'sometimes|string|email|max:255|unique:users,email,' . $user->id,
            'password' => 'sometimes|string|min:6',
            'role' => 'sometimes|string|in:admin,user',
            'position' => 'nullable|string|max:255',
            'phone' => 'nullable|string|max:255',
            'bio' => 'nullable|string|max:1000',
        ]);

        if ($user->id === $request->user()->id && isset($validated['role']) && $validated['role'] !== 'admin') {
            return response()->json([
                'message' => 'Admin utama tidak dapat menurunkan role sendiri dari admin.'
            ], 422);
        }

        foreach ($validated as $field => $value) {
            if ($field === 'password') {
                $user->password = Hash::make($value);
                continue;
            }

            $user->{$field} = $value;
        }

        $user->save();

        return response()->json([
            'message' => 'User berhasil diperbarui.',
            'user' => $this->sanitizeUser($user->fresh()),
        ]);
    }

    public function deleteUser(Request $request, User $user)
    {
        $this->ensureAdmin($request);

        if ($request->user()->id === $user->id) {
            return response()->json([
                'message' => 'Admin tidak dapat menghapus akun sendiri.'
            ], 422);
        }

        $user->delete();

        return response()->json([
            'message' => 'User berhasil dihapus.'
        ]);
    }

    public function registerDeviceToken(Request $request)
    {
        $validated = $request->validate([
            'device_token' => ['required', 'string', 'max:2048'],
            'platform' => ['nullable', 'string', 'max:32'],
            'device_name' => ['nullable', 'string', 'max:128'],
        ]);

        $user = $request->user();

        $token = UserDeviceToken::updateOrCreate(
            [
                'user_id' => $user->id,
                'device_token' => $validated['device_token'],
            ],
            [
                'platform' => $validated['platform'] ?? null,
                'device_name' => $validated['device_name'] ?? null,
                'last_seen_at' => now(),
            ]
        );

        return response()->json([
            'message' => 'Device token berhasil disinkronkan.',
            'device_token' => $token,
        ]);
    }

    public function removeDeviceToken(Request $request, string $token)
    {
        $deleted = UserDeviceToken::where('user_id', $request->user()->id)
            ->where('device_token', $token)
            ->delete();

        return response()->json([
            'message' => $deleted ? 'Device token berhasil dihapus.' : 'Device token tidak ditemukan.',
            'deleted' => $deleted > 0,
        ]);
    }

    // 4. LOGOUT
    public function logout(Request $request)
    {
        $request->user()->currentAccessToken()->delete();

        return response()->json([
            'message' => 'Berhasil logout.'
        ]);
    }

    protected function ensureAdmin(Request $request): void
    {
        $role = strtolower(trim((string) ($request->user()->role ?? '')));

        if ($role !== 'admin') {
            abort(403, 'Akses ditolak. Hanya admin yang dapat melakukan operasi ini.');
        }
    }

    protected function sanitizeUser(User $user): array
    {
        return [
            'id' => $user->id,
            'name' => $user->name,
            'email' => $user->email,
            'role' => User::normalizeRole($user->role),
            'position' => $user->position,
            'phone' => $user->phone,
            'bio' => $user->bio,
            'preferences' => $user->preferences ?? [],
            'created_at' => $user->created_at,
            'updated_at' => $user->updated_at,
        ];
    }
}