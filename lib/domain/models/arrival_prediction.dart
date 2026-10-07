import 'package:bus_watch/domain/models/geo_point.dart';
import 'package:equatable/equatable.dart';

class ArrivalPrediction extends Equatable {
  const ArrivalPrediction({
    required this.lineName,
    required this.operatorId,
    required this.destinationName,
    required this.eta,
    required this.vehicleLocation,
  });

  final String lineName;
  final String? operatorId;
  final String? destinationName;
  final DateTime eta;
  final GeoPoint? vehicleLocation;

  @override
  List<Object?> get props => [lineName, operatorId, destinationName, eta, vehicleLocation];
}
