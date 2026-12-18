/// A single coordinate on a ride's route, stored in `rides.route_points`.
///
/// Kept framework-agnostic so the model layer does not depend on the Maps SDK.
class RoutePoint {
  final double lat;
  final double lng;

  const RoutePoint({required this.lat, required this.lng});

  factory RoutePoint.fromJson(Map<String, dynamic> json) {
    final lat = _asDouble(json['lat'] ?? json['latitude']);
    final lng = _asDouble(json['lng'] ?? json['longitude']);
    return RoutePoint(lat: lat, lng: lng);
  }

  Map<String, dynamic> toJson() => {'lat': lat, 'lng': lng};

  static double _asDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }
}
