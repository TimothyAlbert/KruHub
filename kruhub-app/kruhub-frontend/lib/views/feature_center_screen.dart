import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest_all.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

import '../services/api_service.dart';

class FeatureCenterScreen extends StatefulWidget {
  const FeatureCenterScreen({super.key});

  @override
  State<FeatureCenterScreen> createState() => _FeatureCenterScreenState();
}

class _FeatureCenterScreenState extends State<FeatureCenterScreen> {
  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  bool _isLoading = false;
  bool _locationReady = false;
  bool _notificationReady = false;
  bool _isSharingLocation = false;
  String _statusMessage = 'Siap digunakan';
  String? _errorMessage;
  Position? _currentPosition;
  List<dynamic> _locationCheckpoints = [];
  List<dynamic> _reminderTasks = [];
  List<PendingNotificationRequest> _pendingReminders = [];

  @override
  void initState() {
    super.initState();
    _initializeFeatures();
  }

  Future<void> _initializeFeatures() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final notificationsEnabled = _preferenceEnabled(
        'notifications_enabled',
        defaultValue: true,
      );
      await _initNotifications(requestPermission: notificationsEnabled);
      if (!notificationsEnabled) {
        await _notificationsPlugin.cancelAll();
        _pendingReminders = [];
      } else {
        await _loadPendingReminders();
      }
      if (ApiService.activeProjectId != null) {
        await _loadLocationCheckpoints();
        await _loadReminderTasks();
      }
      if (mounted) {
        setState(() {
          _statusMessage = 'Fitur perangkat siap digunakan';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = error.toString();
          _statusMessage = 'Beberapa fitur belum aktif';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  bool _preferenceEnabled(String key, {required bool defaultValue}) {
    final preferences = ApiService.currentUserProfile?['preferences'];
    if (preferences is Map && preferences[key] is bool) {
      return preferences[key] as bool;
    }
    return defaultValue;
  }

  Future<void> _initNotifications({required bool requestPermission}) async {
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const initSettings = InitializationSettings(android: androidSettings);
    await _notificationsPlugin.initialize(settings: initSettings);

    const channel = AndroidNotificationChannel(
      'kruhub_alerts',
      'KruHub Alerts',
      description: 'Notifikasi penting untuk task, asset, dan status proyek.',
      importance: Importance.max,
    );
    await _notificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(channel);
    const reminderChannel = AndroidNotificationChannel(
      'kruhub_task_reminders',
      'Pengingat Task',
      description: 'Pengingat waktu untuk task project KruHub.',
      importance: Importance.max,
    );
    await _notificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(reminderChannel);

    timezone_data.initializeTimeZones();
    final localTimezone = await FlutterTimezone.getLocalTimezone();
    timezone.setLocalLocation(timezone.getLocation(localTimezone.identifier));

    final status = await Permission.notification.status;
    if (requestPermission && status.isDenied) {
      final granted = await Permission.notification.request();
      if (granted.isGranted && mounted) {
        setState(() => _notificationReady = true);
      }
    } else if (requestPermission && status.isGranted && mounted) {
      setState(() => _notificationReady = true);
    }
  }

  Future<void> _sendNotification() async {
    if (!_preferenceEnabled('notifications_enabled', defaultValue: true)) {
      setState(
        () => _errorMessage = 'Aktifkan notifikasi dari halaman profil.',
      );
      return;
    }
    if (!_notificationReady) {
      setState(() => _errorMessage = 'Izin notifikasi belum diberikan.');
      return;
    }

    final now = DateTime.now();
    final result = await ApiService.sendNotification(
      title: 'Pengingat KruHub',
      body:
          'Pengingat dibuat dari Smart Tools pada ${TimeOfDay.fromDateTime(now).format(context)}.',
    );
    if (!mounted) return;
    if (result['success'] != true) {
      setState(() => _errorMessage = result['message']?.toString());
      return;
    }

    final pushSent = result['data']?['push_sent'] == true;
    const androidDetails = AndroidNotificationDetails(
      'kruhub_alerts',
      'KruHub Alerts',
      channelDescription:
          'Notifikasi penting untuk task, asset, dan status proyek.',
      importance: Importance.max,
      priority: Priority.high,
    );
    const notificationDetails = NotificationDetails(android: androidDetails);

    if (!pushSent) {
      await _notificationsPlugin.show(
        id: now.millisecondsSinceEpoch.remainder(100000),
        title: 'Pengingat KruHub',
        body:
            'Pengingat dibuat dari Smart Tools pada ${TimeOfDay.fromDateTime(now).format(context)}.',
        notificationDetails: notificationDetails,
      );
    }
    if (!mounted) return;
    setState(() {
      _errorMessage = null;
      _statusMessage = 'Notifikasi tersimpan di inbox KruHub';
    });
  }

  Future<void> _loadLocationCheckpoints() async {
    final checkpoints = await ApiService.getTeamLocationCheckpoints();
    if (!mounted) return;
    setState(() => _locationCheckpoints = checkpoints);
  }

  Future<void> _loadReminderTasks() async {
    final tasks = await ApiService.getTasks();
    if (!mounted) return;
    setState(() => _reminderTasks = tasks);
  }

  Future<void> _loadPendingReminders() async {
    final requests = await _notificationsPlugin.pendingNotificationRequests();
    if (!mounted) return;
    setState(() => _pendingReminders = requests);
  }

  Future<void> _scheduleTaskReminder() async {
    if (ApiService.activeProjectId == null) {
      setState(() => _errorMessage = 'Pilih project terlebih dahulu.');
      return;
    }
    if (!_preferenceEnabled('notifications_enabled', defaultValue: true) ||
        !_notificationReady) {
      setState(
        () => _errorMessage = 'Aktifkan notifikasi dan izinnya melalui pengaturan profil/perangkat.',
      );
      return;
    }

    final eligibleTasks = _reminderTasks.where((task) {
      final status = (task['status'] ?? '').toString().toLowerCase();
      return status != 'completed' &&
          int.tryParse(task['id'].toString()) != null;
    }).toList();
    if (eligibleTasks.isEmpty) {
      setState(() => _errorMessage = 'Tidak ada task aktif di project ini.');
      return;
    }

    int? selectedTaskId = int.tryParse(eligibleTasks.first['id'].toString());
    final initialReminder = DateTime.now().add(const Duration(hours: 1));
    var reminderDate = DateTime(
      initialReminder.year,
      initialReminder.month,
      initialReminder.day,
    );
    var reminderTime = TimeOfDay.fromDateTime(initialReminder);
    String? dialogError;

    final selection = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1C1C1E),
          title: const Text(
            'Pengingat Task',
            style: TextStyle(color: Colors.white),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<int>(
                initialValue: selectedTaskId,
                isExpanded: true,
                dropdownColor: const Color(0xFF2C2C2E),
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Pilih task',
                  labelStyle: TextStyle(color: Colors.grey),
                ),
                items: eligibleTasks.map((task) {
                  final taskId = int.parse(task['id'].toString());
                  return DropdownMenuItem(
                    value: taskId,
                    child: Text(
                      task['title']?.toString() ?? 'Task tanpa judul',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: (value) =>
                    setDialogState(() => selectedTaskId = value),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Tanggal',
                  style: TextStyle(color: Colors.white),
                ),
                subtitle: Text(
                  '${reminderDate.day}/${reminderDate.month}/${reminderDate.year}',
                  style: const TextStyle(color: Colors.grey),
                ),
                trailing: const Icon(
                  Icons.calendar_today_outlined,
                  color: Colors.white70,
                ),
                onTap: () async {
                  final today = DateTime.now();
                  final selectedDate = await showDatePicker(
                    context: dialogContext,
                    initialDate:
                        reminderDate.isBefore(
                          DateTime(today.year, today.month, today.day),
                        )
                        ? today
                        : reminderDate,
                    firstDate: DateTime(today.year, today.month, today.day),
                    lastDate: DateTime(today.year + 5),
                  );
                  if (selectedDate != null) {
                    setDialogState(() {
                      reminderDate = selectedDate;
                      dialogError = null;
                    });
                  }
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Waktu',
                  style: TextStyle(color: Colors.white),
                ),
                subtitle: Text(
                  reminderTime.format(dialogContext),
                  style: const TextStyle(color: Colors.grey),
                ),
                trailing: const Icon(Icons.access_time, color: Colors.white70),
                onTap: () async {
                  final selectedTime = await showTimePicker(
                    context: dialogContext,
                    initialTime: reminderTime,
                  );
                  if (selectedTime != null) {
                    setDialogState(() {
                      reminderTime = selectedTime;
                      dialogError = null;
                    });
                  }
                },
              ),
              if (dialogError != null)
                Text(
                  dialogError!,
                  style: const TextStyle(color: Colors.redAccent),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () {
                if (selectedTaskId == null) {
                  setDialogState(
                    () => dialogError = 'Pilih task terlebih dahulu.',
                  );
                  return;
                }
                final scheduledAt = DateTime(
                  reminderDate.year,
                  reminderDate.month,
                  reminderDate.day,
                  reminderTime.hour,
                  reminderTime.minute,
                );
                if (!scheduledAt.isAfter(DateTime.now())) {
                  setDialogState(
                    () => dialogError = 'Waktu pengingat harus di masa depan.',
                  );
                  return;
                }
                Navigator.pop(dialogContext, {
                  'task_id': selectedTaskId,
                  'scheduled_at': scheduledAt,
                });
              },
              child: const Text('Jadwalkan'),
            ),
          ],
        ),
      ),
    );
    if (selection == null || !mounted) return;

    final selectedTask = eligibleTasks.firstWhere(
      (task) => task['id'].toString() == selection['task_id'].toString(),
    );
    final taskTitle = (selectedTask['title'] ?? 'Task').toString();
    final scheduledAt = selection['scheduled_at'] as DateTime;
    final pendingIds = _pendingReminders.map((request) => request.id).toSet();
    var notificationId = DateTime.now().microsecondsSinceEpoch % 0x7fffffff;
    while (pendingIds.contains(notificationId)) {
      notificationId = (notificationId + 1) % 0x7fffffff;
    }

    try {
      await _notificationsPlugin.zonedSchedule(
        id: notificationId,
        title: 'Pengingat task',
        body: 'Waktunya mengerjakan: $taskTitle',
        scheduledDate: timezone.TZDateTime.from(scheduledAt, timezone.local),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'kruhub_task_reminders',
            'Pengingat Task',
            channelDescription: 'Pengingat waktu untuk task project KruHub.',
            importance: Importance.max,
            priority: Priority.high,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: scheduledAt.toIso8601String(),
      );
      await _loadPendingReminders();
      if (!mounted) return;
      setState(() {
        _errorMessage = null;
        _statusMessage = 'Pengingat task berhasil dijadwalkan.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = error.toString());
    }
  }

  Future<void> _cancelTaskReminder(int notificationId) async {
    try {
      await _notificationsPlugin.cancel(id: notificationId);
      await _loadPendingReminders();
    } catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = error.toString());
    }
  }

  Future<void> _deleteLocationCheckpoint() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C1E),
        title: const Text(
          'Hapus checkpoint?',
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          'Lokasi terbaru Anda akan dihapus dari project.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final result = await ApiService.deleteTeamLocationCheckpoint();
    if (!mounted) return;
    if (result['success'] != true) {
      setState(
        () => _errorMessage =
            result['message']?.toString() ?? 'Gagal menghapus checkpoint.',
      );
      return;
    }
    await _loadLocationCheckpoints();
    if (!mounted) return;
    setState(() {
      _errorMessage = null;
      _statusMessage = 'Checkpoint lokasi Anda telah dihapus.';
    });
  }

  Future<void> _shareLocationCheckpoint() async {
    if (ApiService.activeProjectId == null) {
      setState(() => _errorMessage = 'Pilih project terlebih dahulu.');
      return;
    }
    if (!_preferenceEnabled('location_tracking', defaultValue: false)) {
      setState(
        () => _errorMessage = 'Izinkan berbagi lokasi project melalui pengaturan profil terlebih dahulu.',
      );
      return;
    }
    setState(() {
      _isLoading = true;
      _isSharingLocation = true;
      _errorMessage = null;
    });

    try {
      var permission = await Permission.locationWhenInUse.status;
      if (permission.isPermanentlyDenied) {
        throw Exception(
          'Izin lokasi ditolak permanen. Aktifkan dari pengaturan ponsel.',
        );
      }
      if (!permission.isGranted) {
        permission = await Permission.locationWhenInUse.request();
      }
      if (!permission.isGranted) {
        throw Exception('Izin lokasi tidak diberikan.');
      }
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('Layanan lokasi belum aktif.');
      }

      final position = await Geolocator.getCurrentPosition();
      final result = await ApiService.shareTeamLocationCheckpoint(
        latitude: position.latitude,
        longitude: position.longitude,
      );
      if (result['success'] != true) {
        throw Exception(
          result['message']?.toString() ?? 'Gagal membagikan lokasi.',
        );
      }

      await _loadLocationCheckpoints();
      if (!mounted) return;
      setState(() {
        _currentPosition = position;
        _locationReady = true;
        _statusMessage =
            'Checkpoint tersimpan. Lokasi sebelumnya telah digantikan.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isSharingLocation = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F10),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F0F10),
        title: const Text('Smart Tools', style: TextStyle(color: Colors.white)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: Colors.white),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_errorMessage != null)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.red.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.redAccent),
                        ),
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(color: Colors.white),
                        ),
                      )
                    else
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1C1C1E),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _statusMessage,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    const SizedBox(height: 20),
                    _featureCard(
                      title: 'Lokasi',
                      subtitle: _currentPosition == null
                          ? 'Simpan checkpoint lokasi ke project dengan menekan Bagikan.'
                          : 'Lat: ${_currentPosition!.latitude.toStringAsFixed(4)}, Long: ${_currentPosition!.longitude.toStringAsFixed(4)}',
                      icon: Icons.location_on_outlined,
                      enabled: _locationReady,
                      actionLabel: _isSharingLocation ? 'Menyimpan' : 'Bagikan',
                      onPressed: _isSharingLocation
                          ? null
                          : _shareLocationCheckpoint,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Checkpoint hanya dikirim saat Anda menekan Bagikan; '
                      'lokasi sebelumnya akan diganti, tanpa pelacakan latar belakang.',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                    if (_locationCheckpoints.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      const Text(
                        'Checkpoint lokasi project',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ..._locationCheckpoints.map(_buildLocationCheckpoint),
                      if (_locationCheckpoints.any(
                        (checkpoint) =>
                            checkpoint['user_id']?.toString() ==
                            ApiService.currentUserId?.toString(),
                      ))
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: _deleteLocationCheckpoint,
                            icon: const Icon(Icons.delete_outline),
                            label: const Text('Hapus checkpoint saya'),
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.redAccent,
                            ),
                          ),
                        ),
                    ],
                    const SizedBox(height: 12),
                    _featureCard(
                      title: 'Notifikasi',
                      subtitle: 'Kirim notifikasi sekarang ke inbox KruHub.',
                      icon: Icons.notifications_active_outlined,
                      enabled: _notificationReady,
                      actionLabel: 'Kirim',
                      onPressed: _sendNotification,
                    ),
                    const SizedBox(height: 12),
                    _featureCard(
                      title: 'Pengingat Task',
                      subtitle: 'Pilih task aktif, lalu tentukan tanggal dan waktu pengingat.',
                      icon: Icons.alarm_outlined,
                      enabled: _pendingReminders.isNotEmpty,
                      actionLabel: 'Jadwalkan',
                      onPressed: _scheduleTaskReminder,
                    ),
                    if (_pendingReminders.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      const Text(
                        'Pengingat terjadwal di perangkat ini',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ..._pendingReminders.map(_buildScheduledReminder),
                    ],
                    const SizedBox(height: 20),
                    const Text(
                      'Manfaat fitur ini',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      '• Checkpoint lokasi dibagikan secara manual dan terlihat sesuai role project.\n'
                      '• Pengingat task dijadwalkan di perangkat ini dan dapat dibatalkan kapan saja.\n'
                      '• Notifikasi umum tersimpan di inbox project.',
                      style: TextStyle(color: Colors.grey, height: 1.6),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _featureCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool enabled,
    String? actionLabel,
    required VoidCallback? onPressed,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: enabled
                  ? Colors.white.withValues(alpha: 0.12)
                  : const Color(0xFF2C2C2E),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: Colors.white),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: onPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: enabled ? Colors.white : const Color(0xFF2C2C2E),
              foregroundColor: enabled ? Colors.black : Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(actionLabel ?? (enabled ? 'Aktif' : 'Coba')),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationCheckpoint(dynamic checkpoint) {
    final latitude = num.tryParse(checkpoint['latitude']?.toString() ?? '');
    final longitude = num.tryParse(checkpoint['longitude']?.toString() ?? '');
    final recordedAt = DateTime.tryParse(
      checkpoint['recorded_at']?.toString() ?? '',
    );
    final coordinates = latitude == null || longitude == null
        ? 'Koordinat tidak tersedia'
        : '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';
    final division = checkpoint['division']?.toString();
    final details = [
      if (division != null && division.isNotEmpty) division,
      coordinates,
      if (recordedAt != null) recordedAt.toLocal().toString(),
    ].join(' · ');

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(14),
      ),
      child: ListTile(
        leading: const Icon(Icons.location_on_outlined, color: Colors.white70),
        title: Text(
          checkpoint['name']?.toString() ?? 'Anggota project',
          style: const TextStyle(color: Colors.white),
        ),
        subtitle: Text(details, style: const TextStyle(color: Colors.grey)),
      ),
    );
  }

  Widget _buildScheduledReminder(PendingNotificationRequest request) {
    final scheduledAt = DateTime.tryParse(request.payload ?? '');
    final localScheduledAt = scheduledAt?.toLocal();
    final scheduledLabel = localScheduledAt == null
        ? ''
        : 'Jadwal: ${localScheduledAt.day}/${localScheduledAt.month}/${localScheduledAt.year} '
              '${TimeOfDay.fromDateTime(localScheduledAt).format(context)}';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(14),
      ),
      child: ListTile(
        title: Text(
          request.title ?? 'Pengingat task',
          style: const TextStyle(color: Colors.white),
        ),
        subtitle: Text(
          [
            if (request.body?.isNotEmpty == true) request.body!,
            if (scheduledLabel.isNotEmpty) scheduledLabel,
          ].join('\n'),
          style: const TextStyle(color: Colors.grey),
        ),
        trailing: IconButton(
          tooltip: 'Batalkan pengingat',
          onPressed: () => _cancelTaskReminder(request.id),
          icon: const Icon(Icons.close, color: Colors.white70),
        ),
      ),
    );
  }
}
