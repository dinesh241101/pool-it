import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class AppNotification {
  final String title;
  final String body;
  final String time;
  final IconData icon;
  final Color color;
  const AppNotification(this.title, this.body, this.time, this.icon, this.color);
}

class NotificationsScreen extends StatelessWidget {
  final List<AppNotification> notifications;
  const NotificationsScreen({super.key, required this.notifications});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: notifications.isEmpty
          ? const Center(child: Text('No notifications yet'))
          : ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: notifications.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final n = notifications[i];
                return Card(
                  margin: EdgeInsets.zero,
                  child: ListTile(
                    leading: CircleAvatar(backgroundColor: n.color.withValues(alpha: 0.12), child: Icon(n.icon, color: n.color)),
                    title: Text(n.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(n.body),
                    trailing: Text(n.time, style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
                  ),
                );
              },
            ),
    );
  }
}
