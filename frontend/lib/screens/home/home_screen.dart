import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/ride_provider.dart';
import '../../providers/chat_provider.dart';
import '../../providers/app_config_provider.dart';
import '../../models/ride_model.dart';
import '../../models/booking_model.dart';
import '../../core/theme/app_theme.dart';
import '../rides/create_ride_screen.dart';
import '../rides/search_ride_screen.dart';
import '../rides/ride_detail_screen.dart';
import '../chat/chat_screen.dart';
import '../quiz/quiz_screen.dart';
import '../admin/admin_config_screen.dart';
import '../tracking/live_tracking_screen.dart';
import '../notifications/notifications_screen.dart';
import '../onboarding/rider_verification_screen.dart';
import '../profile/profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final List<AppNotification> _notifications = [
    const AppNotification('Welcome to Pool-It', 'Set your role and start sharing routes safely.', 'now', Icons.info_outline, AppTheme.primaryColor),
  ];
  @override
  void initState() {
    super.initState();
    _initData();
  }

  Future<void> _initData() async {
    final auth = context.read<AuthProvider>();
    final rideProv = context.read<RideProvider>();
    await rideProv.init(userId: auth.currentUser?.id);
    if (!mounted) return;
    final chatProv = context.read<ChatProvider>();
    await chatProv.init();
  }

  Future<void> _openQuiz() async {
    final config = context.read<AppConfigProvider>();
    final url = await config.getQuizUrl();
    if (!mounted) return;
    if (url == null || url.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Quiz is not configured yet. Check back later.')));
      return;
    }
    Navigator.push(context, MaterialPageRoute(builder: (_) => QuizScreen(url: url)));
  }

  void _openAdminConfig() {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminConfigScreen()));
  }

  Widget _topIcon(IconData icon, String tooltip, VoidCallback onPressed) {
    return Container(
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(12)),
      child: IconButton(icon: Icon(icon, color: Colors.white), tooltip: tooltip, onPressed: onPressed),
    );
  }

  void _pushNotification(AppNotification n) {
    setState(() => _notifications.insert(0, n));
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final rideProv = context.watch<RideProvider>();
    final user = auth.currentUser;
    final roleLabel = auth.role == 'rider' ? 'Rider mode' : auth.role == 'both' ? 'Passenger + Rider' : 'Passenger mode';

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 190,
            floating: false,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF43A047), Color(0xFF2E7D32)],
                  ),
                ),
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 40, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Hello, ${user?.name ?? 'User'}!',
                                    style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(roleLabel, style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 14)),
                                  const SizedBox(height: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(20)),
                                    child: Text(auth.isRiderVerified ? 'Rider verified' : 'Passenger ready • Rider verification pending', style: const TextStyle(color: Colors.white, fontSize: 11)),
                                  ),
                                ],
                              ),
                            ),
                            Row(
                              children: [
                                if (user?.isAdmin == true) ...[
                                  _topIcon(Icons.admin_panel_settings, 'Admin Settings', _openAdminConfig),
                                  const SizedBox(width: 8),
                                ],
                                _topIcon(Icons.notifications_outlined, 'Notifications', () => Navigator.push(context, MaterialPageRoute(builder: (_) => NotificationsScreen(notifications: _notifications)))),
                                const SizedBox(width: 8),
                                _topIcon(Icons.person_outline, 'Profile & settings', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileScreen()))),
                                const SizedBox(width: 8),
                                _topIcon(Icons.swap_horiz, 'Switch role mode', () => auth.toggleDriverMode()),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: _QuickActionCard(
                      icon: Icons.search,
                      label: 'Find a Ride',
                      color: AppTheme.secondaryColor,
                      gradientColors: const [Color(0xFF1E88E5), Color(0xFF1565C0)],
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SearchRideScreen())),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _QuickActionCard(
                      icon: Icons.add_circle_outline,
                      label: 'Offer a Ride',
                      color: AppTheme.primaryColor,
                      gradientColors: const [Color(0xFF43A047), Color(0xFF2E7D32)],
                      onTap: () {
                        if (!auth.canOfferRides) {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Switch to Rider/Both role to offer rides.')));
                          return;
                        }
                        if (!auth.isRiderVerified) {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const RiderVerificationScreen()));
                          return;
                        }
                        Navigator.push(context, MaterialPageRoute(builder: (_) => const CreateRideScreen()));
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: _QuickActionCard(
                icon: Icons.shield_outlined,
                label: 'Safety centre (SOS & trip share)',
                color: AppTheme.errorColor,
                gradientColors: const [Color(0xFFE53935), Color(0xFFC62828)],
                onTap: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('SOS shares live location with emergency contacts (demo). Use Live trip screen during an active ride.'))),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: _QuickActionCard(
                icon: Icons.quiz_outlined,
                label: 'Quiz & Riddles',
                color: const Color(0xFFFB8C00),
                gradientColors: const [Color(0xFFFB8C00), Color(0xFFEF6C00)],
                onTap: _openQuiz,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Text(
                'My Rides',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, color: AppTheme.textPrimary),
              ),
            ),
          ),
          _buildRidesList(context, user, rideProv),
        ],
      ),
    );
  }

  Widget _buildRidesList(BuildContext context, dynamic user, RideProvider rideProv) {
    final userId = user?.id ?? '';
    final userRides = rideProv.getUserRides(userId);
    final userBookings = rideProv.getUserBookings(userId);

    final completedRideIds = rideProv.completedRides.map((r) => r.id).toSet();

    final upcomingItems = <_RideItem>[];
    final completedItems = <_RideItem>[];

    for (final ride in userRides) {
      final item = _RideItem(ride: ride, isDriver: true, booking: null);
      if (completedRideIds.contains(ride.id)) {
        completedItems.add(item);
      } else {
        upcomingItems.add(item);
      }
    }

    for (final booking in userBookings) {
      final ride = rideProv.getRideById(booking.rideId);
      if (ride != null) {
        final item = _RideItem(ride: ride, isDriver: false, booking: booking);
        if (booking.status == 'completed') {
          completedItems.add(item);
        } else {
          upcomingItems.add(item);
        }
      }
    }

    final totalItems = upcomingItems.length + completedItems.length;

    if (totalItems == 0) {
      return SliverToBoxAdapter(
        child: Card(
          margin: const EdgeInsets.all(16),
          child: Padding(
            padding: const EdgeInsets.all(40),
            child: Column(
              children: [
                Icon(Icons.directions_car, size: 56, color: AppTheme.textSecondary.withValues(alpha: 0.4)),
                const SizedBox(height: 16),
                Text(
                  'No rides yet',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 8),
                Text(
                  'Find or offer a ride to get started',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppTheme.textSecondary),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return SliverList(
      delegate: SliverChildListDelegate([
        if (upcomingItems.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Row(
              children: [
                Icon(Icons.schedule, size: 18, color: AppTheme.primaryColor),
                const SizedBox(width: 6),
                Text(
                  'Upcoming (${upcomingItems.length})',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: AppTheme.textPrimary),
                ),
              ],
            ),
          ),
          ...upcomingItems.map(
            (item) => _RideCard(
              item: item,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RideDetailScreen(ride: item.ride))),
              onChat: () => _openChat(context, item),
              onTrack: () => _openTracking(context, item),
              onStartRoute: item.isDriver ? () => _startRoute(context, item) : null,
            ),
          ),
        ],
        if (completedItems.isNotEmpty) ...[
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Row(
              children: [
                Icon(Icons.check_circle, size: 18, color: AppTheme.successColor),
                const SizedBox(width: 6),
                Text(
                  'Completed (${completedItems.length})',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: AppTheme.textPrimary),
                ),
              ],
            ),
          ),
          ...completedItems.map(
            (item) => _RideCard(
              item: item,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RideDetailScreen(ride: item.ride))),
              onChat: () => _openChat(context, item),
              onTrack: () => _openTracking(context, item),
              onStartRoute: null,
            ),
          ),
          const SizedBox(height: 16),
        ],
      ]),
    );
  }

  void _openChat(BuildContext context, _RideItem item) {
    final ride = item.ride;
    final chatPartnerName = item.isDriver ? item.booking?.riderName ?? 'Passenger' : ride.driverName;
    final chatPartnerId = item.isDriver ? item.booking?.riderId ?? '' : ride.driverId;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(ride: ride, chatPartnerName: chatPartnerName, chatPartnerId: chatPartnerId),
      ),
    );
  }

  void _openTracking(BuildContext context, _RideItem item) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => LiveTrackingScreen(ride: item.ride, isDriver: item.isDriver)));
  }

  void _startRoute(BuildContext context, _RideItem item) {
    _pushNotification(AppNotification(
      'Your ride is starting now',
      'Driver ${item.ride.driverName} started ${item.ride.source} → ${item.ride.destination}. Pickup at ${item.ride.source}.',
      'now',
      Icons.directions_car,
      AppTheme.primaryColor,
    ));
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Passengers notified: "Your ride is starting now". Live location sharing is on.')));
    _openTracking(context, item);
  }
}

class _RideItem {
  final RideModel ride;
  final bool isDriver;
  final BookingModel? booking;

  const _RideItem({required this.ride, required this.isDriver, this.booking});
}

class _QuickActionCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final List<Color> gradientColors;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.icon,
    required this.label,
    required this.color,
    required this.gradientColors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(colors: gradientColors, begin: Alignment.topLeft, end: Alignment.bottomRight),
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            child: Column(
              children: [
                Icon(icon, size: 36, color: Colors.white),
                const SizedBox(height: 10),
                Text(
                  label,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RideCard extends StatelessWidget {
  final _RideItem item;
  final VoidCallback onTap;
  final VoidCallback onChat;
  final VoidCallback onTrack;
  final VoidCallback? onStartRoute;

  const _RideCard({required this.item, required this.onTap, required this.onChat, required this.onTrack, this.onStartRoute});

  @override
  Widget build(BuildContext context) {
    final ride = item.ride;
    final isCompleted = ride.status == 'completed';

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: isCompleted ? Border.all(color: Colors.green.shade100) : null,
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: isCompleted
                              ? [Colors.grey.shade400, Colors.grey.shade500]
                              : [AppTheme.primaryColor, AppTheme.primaryDark],
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Text(
                          ride.driverName.isNotEmpty ? ride.driverName[0].toUpperCase() : '?',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.isDriver ? 'You (Driver)' : ride.driverName,
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                          ),
                          if (ride.vehicleInfo.isNotEmpty)
                            Text(ride.vehicleInfo, style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isCompleted ? Colors.green.shade50 : AppTheme.primaryColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        isCompleted ? 'Completed' : 'Upcoming',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: isCompleted ? AppTheme.successColor : AppTheme.primaryColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _RouteTimeline(ride: ride),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(Icons.access_time, size: 14, color: AppTheme.textSecondary),
                    const SizedBox(width: 4),
                    Expanded(child: Text(_formatDateTime(ride.dateTime), style: TextStyle(color: AppTheme.textSecondary, fontSize: 12), overflow: TextOverflow.ellipsis)),
                    if (!item.isDriver && item.booking != null) ...[
                      Icon(Icons.event_seat, size: 14, color: AppTheme.textSecondary),
                      const SizedBox(width: 4),
                      Text('${item.booking!.seatsBooked} seat(s)', style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                      const SizedBox(width: 8),
                    ],
                    TextButton.icon(onPressed: onTrack, icon: const Icon(Icons.my_location, size: 16), label: const Text('Track'), style: TextButton.styleFrom(visualDensity: VisualDensity.compact)),
                    IconButton(
                      icon: Icon(Icons.chat_bubble_outline, size: 20, color: isCompleted ? Colors.grey.shade600 : AppTheme.primaryColor),
                      onPressed: onChat,
                      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                      padding: EdgeInsets.zero,
                      tooltip: isCompleted ? 'View Chat' : 'Chat',
                    ),
                  ],
                ),
                if (onStartRoute != null) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: onStartRoute,
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Start Route (notify passengers)'),
                      style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 44)),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatDateTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inDays == 0) {
      return 'Today, ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } else if (diff.inDays == 1) {
      return 'Yesterday, ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } else {
      return '${dt.day}/${dt.month}/${dt.year}';
    }
  }
}

class _RouteTimeline extends StatelessWidget {
  final RideModel ride;

  const _RouteTimeline({required this.ride});

  @override
  Widget build(BuildContext context) {
    final stops = [ride.source, ride.destination];
    final stopColors = [AppTheme.primaryColor, AppTheme.errorColor];

    return Column(
      children: List.generate(stops.length, (index) {
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 28,
                child: Column(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: stopColors[index],
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                        boxShadow: [
                          BoxShadow(
                            color: stopColors[index].withValues(alpha: 0.3),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                    if (index < stops.length - 1) Expanded(child: Container(width: 2, color: Colors.grey.shade300)),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Padding(
                padding: EdgeInsets.only(top: index == 0 ? 0 : 4, bottom: index < stops.length - 1 ? 4 : 0),
                child: Text(
                  stops[index],
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: index == 0 || index == stops.length - 1 ? FontWeight.w600 : FontWeight.normal,
                    color: stopColors[index],
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}
