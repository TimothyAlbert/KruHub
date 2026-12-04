import 'package:flutter/material.dart';

import '../services/api_service.dart';

void openNotificationInbox(BuildContext context) {
  Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (context) => const NotificationInboxScreen(),
    ),
  );
}

class NotificationInboxScreen extends StatefulWidget {
  const NotificationInboxScreen({super.key});

  @override
  State<NotificationInboxScreen> createState() =>
      _NotificationInboxScreenState();
}

class _NotificationInboxScreenState extends State<NotificationInboxScreen> {
  List<dynamic> _notifications = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final notifications = await ApiService.getNotifications();
      if (mounted) setState(() => _notifications = notifications);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _markRead(Map<String, dynamic> notification) async {
    final id = notification['id']?.toString();
    if (id == null || notification['read_at'] != null) return;
    try {
      await ApiService.markNotificationRead(id);
      if (!mounted) return;
      final readAt = DateTime.now().toIso8601String();
      setState(() {
        _notifications = _notifications.map((item) {
          final itemMap = Map<String, dynamic>.from(item);
          return itemMap['id']?.toString() == id
              ? {...itemMap, 'read_at': readAt}
              : item;
        }).toList();
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memperbarui notifikasi: $error'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _markAllRead() async {
    try {
      await ApiService.markAllNotificationsRead();
      await _loadNotifications();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memperbarui notifikasi: $error'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasUnread = _notifications.any(
      (notification) => notification['read_at'] == null,
    );
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F10),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F0F10),
        foregroundColor: Colors.white,
        title: const Text('Notifikasi'),
        actions: [
          if (hasUnread)
            TextButton(
              onPressed: _markAllRead,
              child: const Text(
                'Tandai dibaca',
                style: TextStyle(color: Colors.white),
              ),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.white))
          : _error != null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error!, style: const TextStyle(color: Colors.white70)),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed: _loadNotifications,
                    child: const Text('Coba lagi'),
                  ),
                ],
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadNotifications,
              color: Colors.white,
              child: _notifications.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: const [
                        SizedBox(height: 180),
                        Center(
                          child: Text(
                            'Belum ada notifikasi.',
                            style: TextStyle(color: Colors.grey),
                          ),
                        ),
                      ],
                    )
                  : ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      itemCount: _notifications.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final item = Map<String, dynamic>.from(
                          _notifications[index],
                        );
                        final unread = item['read_at'] == null;
                        return ListTile(
                          onTap: () => _markRead(item),
                          tileColor: const Color(0xFF1C1C1E),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          leading: Icon(
                            unread
                                ? Icons.notifications_active_outlined
                                : Icons.notifications_none_outlined,
                            color: unread ? Colors.white : Colors.grey,
                          ),
                          title: Text(
                            item['title']?.toString() ?? 'KruHub',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: unread
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                          subtitle: Text(
                            item['body']?.toString() ?? '',
                            style: const TextStyle(color: Colors.grey),
                          ),
                          trailing: unread
                              ? const Icon(
                                  Icons.circle,
                                  color: Color(0xFFE67E22),
                                  size: 9,
                                )
                              : null,
                        );
                      },
                    ),
            ),
    );
  }
}
