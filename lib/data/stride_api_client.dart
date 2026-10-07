import 'dart:convert';

import 'package:bus_watch/domain/models/bus_line.dart';
import 'package:bus_watch/domain/models/bus_stop.dart';
import 'package:bus_watch/domain/models/geo_point.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

class StrideApiException implements Exception {
  StrideApiException(this.message);

  final String message;

  @override
  String toString() => 'StrideApiException: $message';
}

class StrideApiClient {
  StrideApiClient(this._httpClient);

  final http.Client _httpClient;

  static const _host = 'open-bus-stride-api.hasadna.org.il';
  static const _stopsPageSize = 15000;

  List<BusStop>? _allStopsCache;

  Future<List<BusStop>> searchStopsByName(String query) async {
    final stops = await _loadAllStops();
    final lowerQuery = query.toLowerCase();
    return stops.where((stop) => stop.name.toLowerCase().contains(lowerQuery)).toList();
  }

  Future<List<BusStop>> _loadAllStops() async {
    final cached = _allStopsCache;
    if (cached != null) return cached;

    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final stops = <BusStop>[];
    var offset = 0;

    while (true) {
      final items = await _getJsonArray('/gtfs_stops/list', {
        'date_from': today,
        'date_to': today,
        'limit': '$_stopsPageSize',
        'offset': '$offset',
      });
      stops.addAll(items.map(_parseStop));
      if (items.length < _stopsPageSize) break;
      offset += _stopsPageSize;
    }

    _allStopsCache = stops;
    return stops;
  }

  BusStop _parseStop(Map<String, dynamic> item) {
    return BusStop(
      id: item['id'].toString(),
      stopCode: item['code'] as int,
      name: item['name'] as String,
      city: item['city'] as String?,
      location: GeoPoint(
        latitude: (item['lat'] as num).toDouble(),
        longitude: (item['lon'] as num).toDouble(),
      ),
    );
  }

  Future<List<BusLine>> findLinesServingStop({
    required String stopCode,
    required DateTime date,
  }) async {
    final dateString = DateFormat('yyyy-MM-dd').format(date);
    final startOfDay = DateTime(date.year, date.month, date.day);
    final endOfDay = startOfDay.add(const Duration(days: 1)).subtract(const Duration(seconds: 1));

    final items = await _getJsonArray('/gtfs_ride_stops/list', {
      'gtfs_stop__code': stopCode,
      'gtfs_stop__date_from': dateString,
      'gtfs_stop__date_to': dateString,
      'arrival_time_from': startOfDay.toUtc().toIso8601String(),
      'arrival_time_to': endOfDay.toUtc().toIso8601String(),
      'limit': '2000',
    });

    final seenKeys = <String>{};
    final lines = <BusLine>[];
    for (final item in items) {
      final routeShortName = item['gtfs_route__route_short_name'] as String;
      final operatorRef = item['gtfs_route__operator_ref'] as int?;
      final key = '$routeShortName-$operatorRef';
      if (!seenKeys.add(key)) continue;

      lines.add(BusLine(
        lineRef: item['gtfs_route__line_ref'].toString(),
        routeShortName: routeShortName,
        routeLongName: item['gtfs_route__route_long_name'] as String?,
        agencyName: item['gtfs_route__agency_name'] as String?,
        operatorRef: operatorRef,
      ));
    }
    return lines;
  }

  Future<List<GeoPoint>> fetchLiveVehiclePositions({
    required String lineRef,
    required String operatorRef,
    required DateTime since,
  }) async {
    final items = await _getJsonArray('/siri_vehicle_locations/list', {
      'siri_routes__line_ref': lineRef,
      'siri_routes__operator_ref': operatorRef,
      'recorded_at_time_from': since.toUtc().toIso8601String(),
    });
    return items.map((item) {
      return GeoPoint(
        latitude: (item['lat'] as num).toDouble(),
        longitude: (item['lon'] as num).toDouble(),
      );
    }).toList();
  }

  Future<List<Map<String, dynamic>>> _getJsonArray(
    String path,
    Map<String, String> queryParameters,
  ) async {
    final uri = Uri.https(_host, path, queryParameters);
    final response = await _httpClient.get(uri);

    if (response.statusCode != 200) {
      throw StrideApiException('Request to $path failed with status ${response.statusCode}');
    }

    try {
      final decoded = jsonDecode(response.body);
      if (decoded is! List) {
        throw StrideApiException('Expected a JSON array from $path');
      }
      return decoded.cast<Map<String, dynamic>>();
    } on StrideApiException {
      rethrow;
    } catch (e) {
      throw StrideApiException('Failed to parse response from $path: $e');
    }
  }
}
