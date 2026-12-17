import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import 'settings_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.currentUser;
    final name = user?.name.isNotEmpty == true ? user!.name : 'User';
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'U';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          IconButton(icon: const Icon(Icons.settings_outlined), tooltip: 'Settings', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()))),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  CircleAvatar(radius: 34, backgroundColor: AppTheme.primaryColor, child: Text(initial, style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold))),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text(name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
                        if (auth.isRiderVerified) _badge('Verified', AppTheme.primaryColor),
                      ]),
                      const SizedBox(height: 4),
                      Text(user?.email.isNotEmpty == true ? user!.email : (user?.phone.isNotEmpty == true ? '+91 ${user!.phone}' : 'No contact info'), style: const TextStyle(color: AppTheme.textSecondary)),
                      const SizedBox(height: 6),
                      Text('Role: ${auth.role.isEmpty ? "Passenger" : auth.role}', style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                    ]),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _section(context, 'Personal details', [
            _tile(Icons.person_outline, 'Name', name),
            _tile(Icons.wc, 'Gender', user?.gender.isNotEmpty == true ? user!.gender : 'Not set'),
            _tile(Icons.home_outlined, 'Home area', user?.homeArea.isNotEmpty == true ? user!.homeArea : 'Not set'),
            _tile(Icons.phone_outlined, 'Phone', user?.phone.isNotEmpty == true ? '+91 ${user!.phone}' : 'Not set'),
            _tile(Icons.contact_phone_outlined, 'Emergency contact', user?.emergencyContact.isNotEmpty == true ? user!.emergencyContact : 'Not set'),
          ]),
          const SizedBox(height: 16),
          _section(context, 'Account', [
            _tile(Icons.verified_user_outlined, 'Rider verification', auth.isRiderVerified ? 'Verified' : 'Pending / not verified'),
            _tile(Icons.language, 'Language', user?.language ?? 'English'),
            _tile(Icons.privacy_tip_outlined, 'Show phone to others', (user?.showPhone ?? false) ? 'Yes' : 'No'),
          ]),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit profile & settings'),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () async {
              await context.read<AuthProvider>().logout();
              if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
            },
            icon: const Icon(Icons.logout, color: AppTheme.errorColor),
            label: const Text('Log out', style: TextStyle(color: AppTheme.errorColor)),
          ),
        ],
      ),
    );
  }

  Widget _badge(String text, Color color) {
    return Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)), child: Text(text, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)));
  }

  Widget _section(BuildContext context, String title, List<Widget> children) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 6),
          ...children,
        ]),
      ),
    );
  }

  Widget _tile(IconData icon, String label, String value) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: AppTheme.primaryColor),
      title: Text(label, style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
      subtitle: Text(value, style: const TextStyle(fontSize: 15, color: AppTheme.textPrimary, fontWeight: FontWeight.w500)),
      dense: true,
    );
  }
}
