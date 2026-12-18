import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

enum LocationAccess { granted, denied, permanentlyDenied, serviceDisabled }

/// One row of `public.ride_locations`.
class TrackedPosition {
  final double lat;
  final double lng;
  final String? userId;
  final DateTime recordedAt;

  const TrackedPosition({
    required this.lat,
    required this.lng,
    this.userId,
    required this.recordedAt,
  });

  factory TrackedPosition.fromRow(Map<String, dynamic> row) => TrackedPosition(
        lat: (row['latitude'] as num).toDouble(),
        lng: (row['longitude'] as num).toDouble(),
        userId: row['user_id'] as String?,
        recordedAt: DateTime.tryParse(row['recorded_at']?.toString() ?? '') ?? DateTime.now(),
      );

  static double? _asDouble(dynamic v) {
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v);
    return null;
  }

  factory TrackedPosition.fromPosition(Position p, String userId) => TrackedPosition(
        lat: p.latitude,
        lng: p.longitude,
        userId: userId,
        recordedAt: DateTime.now().toUtc(),
      );
}

/// Device GPS + DB-backed live location sharing.
///
/// Writes are restricted by RLS to the driver of the ride. Passengers read the
/// latest position and receive new ones over Supabase Realtime.
class LocationService {
  static final SupabaseClient _client = Supabase.instance.client;

  static const LocationSettings _settings = LocationSettings(
    accuracy: LocationAccuracy.high,
    distanceFilter: 10,
    timeLimit: Duration(seconds: 20),
  );

  static Future<LocationAccess> checkAccess() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationAccess.serviceDisabled;
    }
    final permission = await Geolocator.checkPermission();
    switch (permission) {
      case LocationPermission.always:
      case LocationPermission.whileInUse:
        return LocationAccess.granted;
      case LocationPermission.denied:
        final requested = await Geolocator.requestPermission();
        return (requested == LocationPermission.always || requested == LocationPermission.whileInUse)
            ? LocationAccess.granted
            : LocationAccess.denied;
      case LocationPermission.deniedForever:
        return LocationAccess.permanentlyDenied;
      case LocationPermission.unableToDetermine:
        return LocationAccess.denied;
    }
  }

  static Future<Position?> currentPosition() async {
    try {
      return await Geolocator.getCurrentPosition(locationSettings: _settings);
    } catch (_) {
      return null;
    }
  }

  static Stream<Position> watchPositions() => Geolocator.getPositionStream(locationSettings: _settings);

  /// Persist a driver's GPS sample. Silently ignores RLS/network failures —
  /// live tracking must never break the driver's UI because a write failed.
  static Future<void> publishPosition({
    required String rideId,
    required String userId,
    required Position position,
  }) async {
    try {
      await _client.from('ride_locations').insert({
        'ride_id': rideId,
        'user_id': userId,
        'latitude': position.latitude,
        'longitude': position.longitude,
        'heading': position.heading,
        'speed': position.speed,
        'recorded_at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (_) {
      // RLS denies this if the caller is not the ride's driver. That is
      // expected for passengers, who only read positions.
    }
  }

  static Future<TrackedPosition?> latestPosition(String rideId) async {
    try {
      final row = await _client
          .from('ride_locations')
          .select('latitude,longitude,user_id,recorded_at')
          .eq('ride_id', rideId)
          .order('recorded_at', ascending: false)
          .limit(1)
          .maybeSingle();
      if (row == null) return null;
      final lat = TrackedPosition._asDouble(row['latitude']);
      final lng = TrackedPosition._asDouble(row['longitude']);
      if (lat == null || lng == null) return null;
      return TrackedPosition(
        lat: lat,
        lng: lng,
        userId: row['user_id'] as String?,
        recordedAt: DateTime.tryParse(row['recorded_at']?.toString() ?? '') ?? DateTime.now(),
      );
    } catch (_) {
      return null;
    }
  }

  /// Subscribe to new position rows for a ride. Caller must unsubscribe.
  static RealtimeChannel subscribeToRide(
    String rideId,
    void Function(TrackedPosition position) onPosition,
  ) {
    final channel = _client.channel('ride_locations:$rideId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'ride_locations',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'ride_id',
            value: rideId,
          ),
          callback: (payload) {
            final lat = TrackedPosition._asDouble(payload.newRecord['latitude']);
            final lng = TrackedPosition._asDouble(payload.newRecord['longitude']);
            if (lat == null || lng == null) return;
            onPosition(TrackedPosition(
              lat: lat,
              lng: lng,
              userId: payload.newRecord['user_id'] as String?,
              recordedAt: DateTime.tryParse(payload.newRecord['recorded_at']?.toString() ?? '') ?? DateTime.now(),
            ));
          },
        )
        .subscribe();
    return channel;
  }

  static Future<void> unsubscribe(RealtimeChannel channel) =>
      _client.removeChannel(channel);
}
