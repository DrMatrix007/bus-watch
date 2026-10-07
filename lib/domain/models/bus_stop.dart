import 'package:bus_watch/domain/models/geo_point.dart';
import 'package:equatable/equatable.dart';

class BusStop extends Equatable {
  const BusStop({
    required this.id,
    required this.stopCode,
    required this.name,
    required this.city,
    required this.location,
  });

  final String id;
  final int? stopCode;
  final String name;
  final String? city;
  final GeoPoint location;

  @override
  List<Object?> get props => [id, stopCode, name, city, location];
}
