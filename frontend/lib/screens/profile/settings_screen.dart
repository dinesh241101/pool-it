import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _homeArea = TextEditingController();
  final _emergency = TextEditingController();
  String _gender = '';
  String _language = 'English';
  bool _showPhone = false;
  bool _notifRide = true;
  bool _notifChat = true;
  bool _notifPromos = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final u = context.read<AuthProvider>().currentUser;
    _name.text = u?.name ?? '';
    _email.text = u?.email ?? '';
    _homeArea.text = u?.homeArea ?? '';
    _emergency.text = u?.emergencyContact ?? '';
    _gender = u?.gender ?? '';
    _language = u?.language.isNotEmpty == true ? u!.language : 'English';
    _showPhone = u?.showPhone ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _homeArea.dispose();
    _emergency.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    await context.read<AuthProvider>().updateProfile(
          name: _name.text.trim(),
          email: _email.text.trim(),
          emergencyContact: _emergency.text.trim(),
          gender: _gender,
          homeArea: _homeArea.text.trim(),
          showPhone: _showPhone,
          language: _language,
        );
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile & settings saved')));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _section('Profile', [
            TextField(controller: _name, decoration: const InputDecoration(labelText: 'Full name', prefixIcon: Icon(Icons.person_outline))),
            const SizedBox(height: 12),
            TextField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.email_outlined))),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _gender.isEmpty ? null : _gender,
              decoration: const InputDecoration(labelText: 'Gender (optional)', prefixIcon: Icon(Icons.wc)),
              items: const [
                DropdownMenuItem(value: 'Female', child: Text('Female')),
                DropdownMenuItem(value: 'Male', child: Text('Male')),
                DropdownMenuItem(value: 'Non-binary', child: Text('Non-binary')),
                DropdownMenuItem(value: 'Prefer not to say', child: Text('Prefer not to say')),
              ],
              onChanged: (v) => setState(() => _gender = v ?? ''),
            ),
            const SizedBox(height: 12),
            TextField(controller: _homeArea, decoration: const InputDecoration(labelText: 'Home area', prefixIcon: Icon(Icons.home_outlined))),
            const SizedBox(height: 12),
            TextField(controller: _emergency, keyboardType: TextInputType.phone, maxLength: 10, decoration: const InputDecoration(labelText: 'Emergency contact', prefixIcon: Icon(Icons.contact_phone_outlined), counterText: '')),
          ]),
          const SizedBox(height: 16),
          _section('Privacy', [
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Show my phone to others'), subtitle: const Text('When off, only your name is shown.'), value: _showPhone, activeColor: AppTheme.primaryColor, onChanged: (v) => setState(() => _showPhone = v)),
          ]),
          const SizedBox(height: 16),
          _section('Notifications', [
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Ride updates'), subtitle: const Text('Booking, start, arrival, delays'), value: _notifRide, activeColor: AppTheme.primaryColor, onChanged: (v) => setState(() => _notifRide = v)),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Chat messages'), value: _notifChat, activeColor: AppTheme.primaryColor, onChanged: (v) => setState(() => _notifChat = v)),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Tips & promotions'), value: _notifPromos, activeColor: AppTheme.primaryColor, onChanged: (v) => setState(() => _notifPromos = v)),
          ]),
          const SizedBox(height: 16),
          _section('App', [
            DropdownButtonFormField<String>(
              value: _language,
              decoration: const InputDecoration(labelText: 'Language', prefixIcon: Icon(Icons.language)),
              items: const [DropdownMenuItem(value: 'English', child: Text('English')), DropdownMenuItem(value: 'Hindi', child: Text('Hindi'))],
              onChanged: (v) => setState(() => _language = v ?? 'English'),
            ),
            const SizedBox(height: 8),
            ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.help_outline, color: AppTheme.primaryColor), title: const Text('Help & FAQ'), trailing: const Icon(Icons.chevron_right), onTap: () => _showHelp(context)),
            ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.info_outline, color: AppTheme.primaryColor), title: const Text('About Pool-It'), subtitle: const Text('Version 1.0.1')),
          ]),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(onPressed: _saving ? null : _save, child: _saving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Save changes', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
          ),
        ],
      ),
    );
  }

  Widget _section(String title, List<Widget> children) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 12),
          ...children,
        ]),
      ),
    );
  }

  void _showHelp(BuildContext context) {
    showModalBottomSheet(context: context, showDragHandle: true, builder: (_) => ListView(
      padding: const EdgeInsets.all(20),
      children: const [
        Text('Help & FAQ', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        SizedBox(height: 12),
        Text('• How do I book? Search a ride, open details, request seats.\n• How do I offer? Switch to Rider/Both, verify, then post a ride.\n• Start Route notifies passengers and shares live location.\n• Use SOS on the live trip screen in emergencies.\n• For payment/cancellation issues, contact support from trip history (coming soon).'),
      ],
    ));
  }
}
