import 'package:equatable/equatable.dart';

class BusLine extends Equatable {
  const BusLine({
    required this.lineRef,
    required this.routeShortName,
    required this.routeLongName,
    required this.agencyName,
    required this.operatorRef,
  });

  final String lineRef;
  final String routeShortName;
  final String? routeLongName;
  final String? agencyName;
  final int? operatorRef;

  @override
  List<Object?> get props => [lineRef, routeShortName, routeLongName, agencyName, operatorRef];
}
