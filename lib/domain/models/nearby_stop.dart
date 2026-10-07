import 'package:bus_watch/domain/models/geo_point.dart';
import 'package:equatable/equatable.dart';

class NearbyStop extends Equatable {
  const NearbyStop({
    required this.code,
    required this.displayName,
    required this.distanceMeters,
    required this.location,
  });

  final String code;
  final String displayName;
  final double distanceMeters;
  final GeoPoint location;

  @override
  List<Object?> get props => [code, displayName, distanceMeters, location];
}
