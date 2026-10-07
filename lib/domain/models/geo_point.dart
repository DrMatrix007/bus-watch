import 'dart:math';

import 'package:equatable/equatable.dart';

class GeoPoint extends Equatable {
  const GeoPoint({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;

  static const double _earthRadiusMeters = 6371000;

  double distanceInMetersTo(GeoPoint other) {
    final lat1 = latitude * pi / 180;
    final lat2 = other.latitude * pi / 180;
    final deltaLat = (other.latitude - latitude) * pi / 180;
    final deltaLon = (other.longitude - longitude) * pi / 180;

    final a = sin(deltaLat / 2) * sin(deltaLat / 2) +
        cos(lat1) * cos(lat2) * sin(deltaLon / 2) * sin(deltaLon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));

    return _earthRadiusMeters * c;
  }

  @override
  List<Object?> get props => [latitude, longitude];
}
