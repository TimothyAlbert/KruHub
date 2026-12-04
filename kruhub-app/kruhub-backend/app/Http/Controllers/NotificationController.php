<?php

namespace App\Http\Controllers;

use App\Models\User;
use App\Models\UserDeviceToken;
use App\Notifications\KruhubNotification;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

class NotificationController extends Controller
{
    public function index(Request $request)
    {
        return response()->json($request->user()->notifications()
            ->latest()
            ->limit(50)
            ->get()
            ->map(fn ($notification) => [
                'id' => $notification->id,
                'title' => $notification->data['title'] ?? 'KruHub',
                'body' => $notification->data['body'] ?? '',
                'type' => $notification->data['type'] ?? 'general',
                'data' => $notification->data['data'] ?? [],
                'read_at' => $notification->read_at,
                'created_at' => $notification->created_at,
            ]));
    }

    public function markRead(Request $request, string $notificationId)
    {
        $notification = $request->user()->notifications()->findOrFail($notificationId);
        $notification->markAsRead();

        return response()->json(['message' => 'Notifikasi ditandai sudah dibaca.']);
    }

    public function markAllRead(Request $request)
    {
        $request->user()->unreadNotifications()->update(['read_at' => now()]);

        return response()->json(['message' => 'Semua notifikasi ditandai sudah dibaca.']);
    }

    public function send(Request $request)
    {
        $validated = $request->validate([
            'title' => ['required', 'string', 'max:200'],
            'body' => ['required', 'string', 'max:500'],
            'user_id' => ['nullable', 'integer', 'exists:users,id'],
            'user_ids' => ['nullable', 'array'],
            'user_ids.*' => ['integer', 'exists:users,id'],
            'type' => ['nullable', 'string', 'max:100'],
            'data' => ['nullable', 'array'],
        ]);

        $userIds = [];
        if (!empty($validated['user_id'])) {
            $userIds[] = (int) $validated['user_id'];
        }

        if (!empty($validated['user_ids'])) {
            foreach ($validated['user_ids'] as $userId) {
                $userIds[] = (int) $userId;
            }
        }

        if (empty($userIds)) {
            $userIds[] = (int) $request->user()->id;
        }

        $userIds = array_values(array_unique($userIds));
        if (strtolower((string) $request->user()->role) !== 'admin' &&
            array_diff($userIds, [(int) $request->user()->id])) {
            return response()->json([
                'message' => 'Anda tidak memiliki izin mengirim notifikasi ke akun lain.',
            ], 403);
        }

        $recipients = User::whereIn('id', $userIds)->get();
        $recipients->each(function (User $user) use ($validated) {
            $user->notify(new KruhubNotification(
                $validated['title'],
                $validated['body'],
                $validated['type'] ?? 'general',
                $validated['data'] ?? [],
            ));
        });

        $pushRecipientIds = $recipients
            ->filter(fn (User $user) => ($user->preferences['notifications_enabled'] ?? true) === true)
            ->pluck('id')
            ->all();

        $deviceTokens = UserDeviceToken::whereIn('user_id', $pushRecipientIds)
            ->pluck('device_token')
            ->filter(fn ($token) => !empty($token))
            ->unique()
            ->values()
            ->all();

        $serverKey = config('services.fcm.server_key');
        if (empty($deviceTokens) || empty($serverKey)) {
            return response()->json([
                'message' => empty($deviceTokens)
                    ? 'Notifikasi tersimpan di inbox; tidak ada device token aktif untuk push.'
                    : 'Notifikasi tersimpan di inbox; FCM_SERVER_KEY belum dikonfigurasi.',
                'recipients' => count($userIds),
                'push_sent' => false,
            ]);
        }

        $payload = [
            'notification' => [
                'title' => $validated['title'],
                'body' => $validated['body'],
            ],
            'data' => array_merge([
                'type' => $validated['type'] ?? 'general',
                'sent_at' => now()->toISOString(),
            ], $validated['data'] ?? []),
            'priority' => 'high',
            'content_available' => true,
        ];

        if (count($deviceTokens) === 1) {
            $payload['to'] = $deviceTokens[0];
        } else {
            $payload['registration_ids'] = $deviceTokens;
        }

        $response = Http::withHeaders([
            'Authorization' => 'key=' . $serverKey,
            'Content-Type' => 'application/json',
        ])->post('https://fcm.googleapis.com/fcm/send', $payload);

        $result = $response->json();

        if ($response->failed()) {
            Log::error('FCM notification send failed.', [
                'status' => $response->status(),
                'body' => $result,
            ]);

            return response()->json([
                'message' => 'Gagal mengirim notifikasi ke FCM.',
                'status' => $response->status(),
                'response' => $result,
            ], $response->status());
        }

        return response()->json([
            'message' => 'Notifikasi berhasil dikirim.',
            'recipients' => count($deviceTokens),
            'push_sent' => true,
            'response' => $result,
        ]);
    }
}
