import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../onboarding/rider_verification_screen.dart';
import 'create_ride_screen.dart';

/// "Offer Ride" tab of the bottom navigation bar.
///
/// Shows the publish-ride form once the user has a rider-capable role and has
/// completed rider verification; otherwise it shows the step needed to unlock
/// the form instead of silently blocking the action.
class OfferRideTab extends StatelessWidget {
  const OfferRideTab({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Offer a Ride')),
      body: !auth.canOfferRides
          ? _GateCard(
              icon: Icons.swap_horiz,
              title: 'Switch to Rider mode',
              message: 'Choose the Rider or Both role to offer rides.',
              actionLabel: 'Enable Rider role',
              onAction: () async {
                await auth.setRole('rider');
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Rider role enabled. Verify yourself to publish rides.')),
                );
              },
            )
          : !auth.isRiderVerified
              ? _GateCard(
                  icon: Icons.verified_user_outlined,
                  title: 'Verify to offer rides',
                  message: 'Passengers see verified riders first. Complete rider verification to publish a ride.',
                  actionLabel: 'Start verification',
                  onAction: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const RiderVerificationScreen()),
                  ),
                )
              : const CreateRideScreen(embedded: true),
    );
  }
}

class _GateCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  const _GateCard({
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(icon, size: 40, color: AppTheme.primaryColor),
                ),
                const SizedBox(height: 16),
                Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                ),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: onAction,
                  icon: const Icon(Icons.arrow_forward),
                  label: Text(actionLabel),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
