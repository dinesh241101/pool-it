import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/location_service.dart';
import '../../core/theme/app_theme.dart';
import '../../models/ride_model.dart';
import '../../providers/auth_provider.dart';

/// Live trip tracking.
///
/// With a Maps key (`--dart-define=GOOGLE_MAPS_API_KEY=...`) and coordinates on
/// the ride this shows a real Google Map: pickup/drop-off markers, the route,
/// the driver's position from `ride_locations`, and the device's GPS position.
/// Without them it falls back to the original schematic demo map so the app
/// still works in keyless development builds.
class LiveTrackingScreen extends StatefulWidget {
  final RideModel ride;
  final bool isDriver;

  const LiveTrackingScreen({super.key, required this.ride, required this.isDriver});

  @override
  State<LiveTrackingScreen> createState() => _LiveTrackingScreenState();
}

class _LiveTrackingScreenState extends State<LiveTrackingScreen> {
  GoogleMapController? _mapController;
  Set<Marker> _markers = <Marker>{};
  Set<Polyline> _polylines = <Polyline>{};

  LatLng? _myPosition;
  TrackedPosition? _driverPosition; // from ride_locations (Supabase)
  TrackedPosition? _simulatedPosition; // fallback when no DB sample exists
  StreamSubscription<Position>? _positionSub;
  RealtimeChannel? _realtimeChannel;

  Timer? _timer;
  double _progress = 0.15; // 0 = start, 1 = pickup
  bool _arrived = false;
  bool _pickedUp = false;
  bool _locationReady = false;
  String? _locationMessage;
  final List<String> _events = [];

  String? _currentUserId;
  bool _canPublish = false;

  bool get _mapAvailable => AppConstants.hasGoogleMapsKey && widget.ride.hasMapCoordinates;

  LatLng get _source => LatLng(widget.ride.sourceLat!, widget.ride.sourceLng!);
  LatLng get _destination => LatLng(widget.ride.destinationLat!, widget.ride.destinationLng!);

  List<LatLng> get _routePoints => [
        _source,
        ...widget.ride.routePoints.map((p) => LatLng(p.lat, p.lng)),
        _destination,
      ];

  TrackedPosition? get _driverOnMap => _driverPosition ?? _simulatedPosition;

  LatLng? get _driverLatLng {
    final driver = _driverOnMap;
    return driver == null ? null : LatLng(driver.lat, driver.lng);
  }

  @override
  void initState() {
    super.initState();
    _currentUserId = context.read<AuthProvider>().currentUser?.id;
    _canPublish = widget.isDriver &&
        _currentUserId != null &&
        widget.ride.driverId == _currentUserId;

    _events.add('Live location sharing is ON.');
    _polylines = _buildPolylines();
    _markers = _buildMarkers();

    _initLocation();

    _timer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!mounted || _arrived) return;
      setState(() {
        _progress = (_progress + 0.08).clamp(0.0, 1.0);
        if (_mapAvailable) {
          final point = _interpolate(_progress);
          _simulatedPosition = TrackedPosition(
            lat: point.latitude,
            lng: point.longitude,
            recordedAt: DateTime.now().toUtc(),
          );
          _markers = _buildMarkers();
        }
        if (_progress >= 0.7 && !_events.contains('Driver is 5 minutes away.')) {
          _events.insert(0, 'Driver is 5 minutes away.');
        }
        if (_progress >= 0.9 && !_events.contains('Driver is nearby (within 500 m).')) {
          _events.insert(0, 'Driver is nearby (within 500 m).');
        }
        if (_progress >= 1.0) {
          _arrived = true;
          _events.insert(0, 'Your driver has arrived at the pickup point.');
        }
      });
    });
  }

  Future<void> _initLocation() async {
    final access = await LocationService.checkAccess();
    if (!mounted) return;
    if (access != LocationAccess.granted) {
      setState(() => _locationMessage = _locationMessageFor(access));
      await _initDriverTracking();
      return;
    }

    final position = await LocationService.currentPosition();
    if (position != null && mounted) {
      setState(() {
        _myPosition = LatLng(position.latitude, position.longitude);
        _locationReady = true;
        _markers = _buildMarkers();
      });
      _positionSub = LocationService.watchPositions().listen(
            _onPosition,
            onError: (_) {
              if (mounted) {
                setState(() => _locationMessage = 'GPS updates are temporarily unavailable.');
              }
            },
          );
    }
    await _initDriverTracking();
  }

  Future<void> _initDriverTracking() async {
    final latest = await LocationService.latestPosition(widget.ride.id);
    if (latest != null && mounted) {
      setState(() {
        _driverPosition = latest;
        _markers = _buildMarkers();
      });
      _recenter(_driverLatLng);
    }

    // The driver publishes its own GPS samples; everyone else listens for them.
    if (!_canPublish) {
      _realtimeChannel = LocationService.subscribeToRide(widget.ride.id, (position) {
        if (!mounted) return;
        setState(() {
          _driverPosition = position;
          _markers = _buildMarkers();
        });
        _recenter(LatLng(position.lat, position.lng));
      });
    }
  }

  void _onPosition(Position position) {
    if (!mounted) return;
    final point = LatLng(position.latitude, position.longitude);
    setState(() {
      _myPosition = point;
      if (_canPublish) {
        _driverPosition = TrackedPosition.fromPosition(position, _currentUserId!);
      }
      _markers = _buildMarkers();
    });
    if (_canPublish) {
      unawaited(LocationService.publishPosition(
        rideId: widget.ride.id,
        userId: _currentUserId!,
        position: position,
      ));
    }
  }

  LatLng _interpolate(double t) => LatLng(
        _source.latitude + (_destination.latitude - _source.latitude) * t,
        _source.longitude + (_destination.longitude - _source.longitude) * t,
      );

  Set<Marker> _buildMarkers() {
    final markers = <Marker>{};

    if (_mapAvailable) {
      markers.add(Marker(
        markerId: MarkerId('source-${widget.ride.id}'),
        position: _source,
        infoWindow: InfoWindow(title: 'Pickup', snippet: widget.ride.source),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
      ));
      markers.add(Marker(
        markerId: MarkerId('destination-${widget.ride.id}'),
        position: _destination,
        infoWindow: InfoWindow(title: 'Drop-off', snippet: widget.ride.destination),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
      ));
    }

    final driver = _driverOnMap;
    if (driver != null) {
      markers.add(Marker(
        markerId: const MarkerId('driver'),
        position: LatLng(driver.lat, driver.lng),
        infoWindow: InfoWindow(title: widget.ride.driverName, snippet: 'Driver'),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
      ));
    }

    final me = _myPosition;
    if (me != null) {
      markers.add(Marker(
        markerId: const MarkerId('me'),
        position: me,
        infoWindow: const InfoWindow(title: 'You are here'),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
      ));
    }
    return markers;
  }

  Set<Polyline> _buildPolylines() {
    if (!_mapAvailable) return <Polyline>{};
    return {
      Polyline(
        polylineId: PolylineId('route-${widget.ride.id}'),
        points: _routePoints,
        color: AppTheme.primaryColor,
        width: 5,
        jointType: JointType.round,
        startCap: Cap.roundCap,
        endCap: Cap.roundCap,
        geodesic: true,
      ),
    };
  }

  CameraPosition get _initialCamera => CameraPosition(
        // Falls back to Connaught Place, Delhi NCR for rides without coordinates.
        target: widget.ride.hasMapCoordinates ? _source : const LatLng(28.6315, 77.2167),
        zoom: 12,
      );

  void _recenter(LatLng? point) {
    final target = point ?? _myPosition;
    if (target != null) {
      _mapController?.animateCamera(CameraUpdate.newLatLngZoom(target, 15));
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _positionSub?.cancel();
    if (_realtimeChannel != null) {
      unawaited(LocationService.unsubscribe(_realtimeChannel!));
    }
    _mapController?.dispose();
    super.dispose();
  }

  String get _eta {
    if (_arrived) return 'Arrived';
    final mins = ((1 - _progress) * 12).ceil();
    return '$mins min';
  }

  @override
  Widget build(BuildContext context) {
    final ride = widget.ride;
    return Scaffold(
      appBar: AppBar(title: const Text('Live trip')),
      body: Column(
        children: [
          Expanded(
            flex: 5,
            child: Stack(
              children: [
                if (_mapAvailable)
                  GoogleMap(
                    initialCameraPosition: _initialCamera,
                    onMapCreated: (controller) => _mapController = controller,
                    markers: _markers,
                    polylines: _polylines,
                    myLocationEnabled: _locationReady,
                    myLocationButtonEnabled: false,
                    zoomControlsEnabled: false,
                    mapToolbarEnabled: false,
                    compassEnabled: true,
                  )
                else
                  Container(
                    width: double.infinity,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFFDDEFE0), Color(0xFFCFE6D4)],
                      ),
                    ),
                    child: CustomPaint(painter: _MapPainter(progress: _progress)),
                  ),
                Positioned(
                  top: 16,
                  left: 16,
                  right: 16,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          const Icon(Icons.my_location, color: AppTheme.primaryColor),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _arrived ? 'Driver has arrived' : 'Driver en route to pickup',
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                                Text(
                                  'Pickup: ${ride.source}  •  ETA: $_eta',
                                  style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: AppTheme.primaryColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              _arrived ? 'ARRIVED' : 'LIVE',
                              style: const TextStyle(
                                color: AppTheme.primaryColor,
                                fontWeight: FontWeight.w700,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (_locationMessage != null)
                  Positioned(
                    top: 88,
                    left: 16,
                    right: 16,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _locationMessage!,
                        style: TextStyle(color: Colors.orange.shade900, fontSize: 12),
                      ),
                    ),
                  ),
                if (!AppConstants.hasGoogleMapsKey)
                  Positioned(
                    bottom: 16,
                    left: 16,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'Demo map — pass GOOGLE_MAPS_API_KEY to enable Google Maps',
                        style: TextStyle(fontSize: 10, color: AppTheme.textSecondary),
                      ),
                    ),
                  ),
                Positioned(
                  right: 16,
                  bottom: 16,
                  child: Column(
                    children: [
                      FloatingActionButton.small(
                        heroTag: 'recenter',
                        backgroundColor: Colors.white,
                        onPressed: () => _recenter(_driverLatLng),
                        child: const Icon(Icons.center_focus_strong, color: AppTheme.primaryColor),
                      ),
                      const SizedBox(height: 10),
                      FloatingActionButton.small(
                        heroTag: 'sos',
                        backgroundColor: Colors.white,
                        onPressed: () => _snack('SOS: emergency contacts would be alerted and live location shared.'),
                        child: const Icon(Icons.sos, color: AppTheme.errorColor),
                      ),
                      const SizedBox(height: 10),
                      FloatingActionButton.small(
                        heroTag: 'share',
                        backgroundColor: Colors.white,
                        onPressed: () => _snack('Trip share link copied (demo).'),
                        child: const Icon(Icons.share_location, color: AppTheme.secondaryColor),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 4,
            child: Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, -2))],
              ),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(4)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: AppTheme.primaryColor,
                        child: Text(
                          ride.driverName.isNotEmpty ? ride.driverName[0].toUpperCase() : '?',
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(ride.driverName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                            Text(
                              '${ride.vehicleInfo.isNotEmpty ? ride.vehicleInfo : 'Vehicle'} • Verified',
                              style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      IconButton(onPressed: () => _snack('Calling driver (demo).'), icon: const Icon(Icons.call, color: AppTheme.primaryColor)),
                      IconButton(onPressed: () => _snack('Open chat from ride details.'), icon: const Icon(Icons.chat_bubble_outline, color: AppTheme.primaryColor)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _statusRow(Icons.trip_origin, AppTheme.primaryColor, 'Pickup', ride.source),
                  _statusRow(Icons.location_on, AppTheme.errorColor, 'Drop-off', ride.destination),
                  if (_locationMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(_locationMessage!, style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                    ),
                  const SizedBox(height: 10),
                  if (_arrived && !widget.isDriver && !_pickedUp)
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          setState(() {
                            _pickedUp = true;
                            _events.insert(0, 'Pickup confirmed. Have a safe ride!');
                          });
                        },
                        icon: const Icon(Icons.check_circle),
                        label: const Text('Confirm pickup'),
                      ),
                    ),
                  if (_pickedUp)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Colors.green.shade50, borderRadius: BorderRadius.circular(12)),
                      child: const Row(
                        children: [
                          Icon(Icons.verified, color: AppTheme.primaryColor),
                          SizedBox(width: 8),
                          Expanded(child: Text('Pickup confirmed. Sharing live route to drop-off.')),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  const Text('Trip updates', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  ..._events.take(5).map(
                        (e) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.notifications_active, size: 16, color: AppTheme.accentColor),
                              const SizedBox(width: 8),
                              Expanded(child: Text(e, style: const TextStyle(fontSize: 13))),
                            ],
                          ),
                        ),
                      ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => _snack('Pickup point help: share a landmark/photo in chat (demo).'),
                    icon: const Icon(Icons.place_outlined),
                    label: const Text('Pickup point help'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusRow(IconData icon, Color color, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Text('$label: ', style: const TextStyle(color: AppTheme.textSecondary)),
          Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }

  String _locationMessageFor(LocationAccess access) {
    switch (access) {
      case LocationAccess.serviceDisabled:
        return 'Location services are off. Enable them to share your position.';
      case LocationAccess.denied:
        return 'Location permission was denied — driver updates are simulated.';
      case LocationAccess.permanentlyDenied:
        return 'Location permission is blocked in app settings — driver updates are simulated.';
      case LocationAccess.granted:
        return 'Waiting for a GPS fix…';
    }
  }

  void _snack(String msg) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}

class _MapPainter extends CustomPainter {
  final double progress;

  _MapPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final roadPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 26
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final routePaint = Paint()
      ..color = AppTheme.primaryColor.withValues(alpha: 0.6)
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..moveTo(size.width * 0.15, size.height * 0.75)
      ..quadraticBezierTo(size.width * 0.2, size.height * 0.35, size.width * 0.5, size.height * 0.45)
      ..quadraticBezierTo(size.width * 0.8, size.height * 0.55, size.width * 0.82, size.height * 0.2);
    canvas.drawPath(path, roadPaint);
    canvas.drawPath(path, routePaint);
    _pin(canvas, Offset(size.width * 0.15, size.height * 0.75), AppTheme.primaryColor);
    _pin(canvas, Offset(size.width * 0.82, size.height * 0.2), AppTheme.errorColor);
    final metrics = path.computeMetrics().toList();
    if (metrics.isEmpty) return;
    final metric = metrics.first;
    final pos = metric.getTangentForOffset(metric.length * progress)!.position;
    canvas.drawCircle(pos, 14, Paint()..color = Colors.white);
    canvas.drawCircle(pos, 11, Paint()..color = AppTheme.secondaryColor);
    final tp = TextPainter(
      text: const TextSpan(text: '🚗', style: TextStyle(fontSize: 12)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
  }

  void _pin(Canvas canvas, Offset o, Color c) {
    canvas.drawCircle(o, 10, Paint()..color = c);
    canvas.drawCircle(o, 4, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _MapPainter old) => old.progress != progress;
}
