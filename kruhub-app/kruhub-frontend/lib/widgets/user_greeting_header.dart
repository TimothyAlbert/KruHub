import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../views/notification_inbox_screen.dart';

class UserAvatar extends StatelessWidget {
  final String? name;
  final double radius;

  const UserAvatar({super.key, this.name, this.radius = 24});

  @override
  Widget build(BuildContext context) {
    final trimmedName = (name ?? '').trim();
    final initial = trimmedName.isEmpty ? '?' : trimmedName[0].toUpperCase();
    return CircleAvatar(
      radius: radius,
      backgroundColor: const Color(0xFF2C2C2E),
      child: Text(
        initial,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: radius * 0.75,
        ),
      ),
    );
  }
}

class UserGreetingHeader extends StatelessWidget {
  const UserGreetingHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final profileName = ApiService.currentUserProfile?['name']
        ?.toString()
        .trim();
    final name = profileName == null || profileName.isEmpty
        ? 'User'
        : profileName;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        UserAvatar(name: name),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Welcome back',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Colors.grey, fontSize: 13),
              ),
              const SizedBox(height: 2),
              Text(
                'Hello, $name 👋',
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 44,
          height: 44,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              color: Color(0xFF1C1C1E),
              shape: BoxShape.circle,
            ),
            child: IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 44, height: 44),
              icon: const Icon(
                Icons.notifications_outlined,
                color: Colors.white,
              ),
              onPressed: () => openNotificationInbox(context),
            ),
          ),
        ),
      ],
    );
  }
}
