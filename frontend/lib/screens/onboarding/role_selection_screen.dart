import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import 'rider_verification_screen.dart';
import '../main/main_screen.dart';

class RoleSelectionScreen extends StatefulWidget {
  const RoleSelectionScreen({super.key});

  @override
  State<RoleSelectionScreen> createState() => _RoleSelectionScreenState();
}

class _RoleSelectionScreenState extends State<RoleSelectionScreen> {
  String _role = 'passenger';

  Future<void> _continue() async {
    final auth = context.read<AuthProvider>();
    await auth.setRole(_role);
    if (!mounted) return;
    if (_role == 'rider' || _role == 'both') {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const RiderVerificationScreen()));
    } else {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainScreen()));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Choose how you use Pool-It')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('One account, both roles.', style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: AppTheme.textSecondary)),
            const SizedBox(height: 20),
            _RoleCard(
              icon: Icons.hail,
              title: 'I want to ride',
              subtitle: 'Book a seat as a passenger',
              selected: _role == 'passenger',
              onTap: () => setState(() => _role = 'passenger'),
            ),
            _RoleCard(
              icon: Icons.directions_car,
              title: 'I want to offer rides',
              subtitle: 'Publish routes as a rider (car or bike)',
              selected: _role == 'rider',
              onTap: () => setState(() => _role = 'rider'),
            ),
            _RoleCard(
              icon: Icons.sync_alt,
              title: 'Both',
              subtitle: 'Switch between passenger and rider anytime',
              selected: _role == 'both',
              onTap: () => setState(() => _role = 'both'),
            ),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(onPressed: _continue, style: ElevatedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))), child: const Text('Continue', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;
  const _RoleCard({required this.icon, required this.title, required this.subtitle, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppTheme.primaryColor : Colors.grey.shade300;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color, width: selected ? 2 : 1),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 2))],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: (selected ? AppTheme.primaryColor : AppTheme.textSecondary).withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: selected ? AppTheme.primaryColor : AppTheme.textSecondary),
              ),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                const SizedBox(height: 4),
                Text(subtitle, style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
              ])),
              Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off, color: selected ? AppTheme.primaryColor : Colors.grey),
            ],
          ),
        ),
      ),
    );
  }
}
