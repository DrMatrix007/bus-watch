import 'dart:convert';

import 'package:bus_watch/domain/models/arrival_prediction.dart';
import 'package:bus_watch/domain/models/geo_point.dart';
import 'package:bus_watch/domain/models/nearby_stop.dart';
import 'package:http/http.dart' as http;

class CurlbusApiException implements Exception {
  CurlbusApiException(this.message);

  final String message;

  @override
  String toString() => 'CurlbusApiException: $message';
}

class CurlbusApiClient {
  CurlbusApiClient(this._httpClient);

  final http.Client _httpClient;

  static const _host = 'curlbus.app';

  Future<List<NearbyStop>> fetchNearbyStops({
    required GeoPoint location,
    required double radiusMeters,
  }) async {
    final json = await _getJson('/nearby', {
      'lat': '${location.latitude}',
      'lon': '${location.longitude}',
      'radius': '${_snapRadiusMeters(radiusMeters)}',
    });
    if (json is! List) {
      throw CurlbusApiException('Expected a JSON array from /nearby');
    }
    return json.cast<Map<String, dynamic>>().map(_parseNearbyStop).toList();
  }

  Future<List<ArrivalPrediction>> fetchStopArrivals(String stopCode) async {
    final json = await _getJson('/$stopCode', const {});
    if (json is! Map<String, dynamic>) {
      throw CurlbusApiException('Expected a JSON object from /$stopCode');
    }
    final errors = json['errors'];
    if (errors != null) {
      throw CurlbusApiException('curlbus reported an error for stop $stopCode: $errors');
    }
    final visits = (json['visits'] as Map<String, dynamic>?)?[stopCode] as List<dynamic>?;
    if (visits == null) return [];
    return visits.cast<Map<String, dynamic>>().map(_parseVisit).toList();
  }

  NearbyStop _parseNearbyStop(Map<String, dynamic> item) {
    return NearbyStop(
      code: item['code'].toString(),
      displayName: _preferredName(item['name'] as Map<String, dynamic>?) ?? item['code'].toString(),
      distanceMeters: (item['distance'] as num).toDouble(),
      location: GeoPoint(
        latitude: _parseDouble((item['location'] as Map<String, dynamic>)['lat']),
        longitude: _parseDouble((item['location'] as Map<String, dynamic>)['lon']),
      ),
    );
  }

  ArrivalPrediction _parseVisit(Map<String, dynamic> visit) {
    final location = visit['location'] as Map<String, dynamic>?;
    final destination = _destinationDetails(visit);
    return ArrivalPrediction(
      lineName: visit['line_name'] as String,
      operatorId: visit['operator_id'] as String?,
      destinationName: _preferredName(destination),
      eta: DateTime.parse(visit['eta'] as String).toLocal(),
      vehicleLocation: location == null
          ? null
          : GeoPoint(
              latitude: _parseDouble(location['lat']),
              longitude: _parseDouble(location['lon']),
            ),
    );
  }

  Map<String, dynamic>? _destinationDetails(Map<String, dynamic> visit) {
    final staticInfo = visit['static_info'] as Map<String, dynamic>?;
    final route = staticInfo?['route'] as Map<String, dynamic>?;
    final destination = route?['destination'] as Map<String, dynamic>?;
    return destination?['name'] as Map<String, dynamic>?;
  }

  String? _preferredName(Map<String, dynamic>? name) {
    return name?['EN'] as String? ?? name?['HE'] as String?;
  }

  double _parseDouble(dynamic value) {
    return value is String ? double.parse(value) : (value as num).toDouble();
  }

  int _snapRadiusMeters(double meters) {
    if (meters <= 5) return 5;
    if (meters <= 10) return 10;
    final clamped = meters.clamp(50, 1000);
    return (clamped / 50).round() * 50;
  }

  Future<dynamic> _getJson(String path, Map<String, String> queryParameters) async {
    final uri = Uri.https(_host, path, queryParameters.isEmpty ? null : queryParameters);
    final response = await _httpClient.get(uri, headers: const {'Accept': 'application/json'});

    if (response.statusCode != 200) {
      throw CurlbusApiException('Request to $path failed with status ${response.statusCode}');
    }

    try {
      return jsonDecode(response.body);
    } catch (e) {
      throw CurlbusApiException('Failed to parse response from $path: $e');
    }
  }
}
