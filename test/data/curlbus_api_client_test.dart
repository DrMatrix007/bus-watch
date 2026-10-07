import 'package:bus_watch/data/curlbus_api_client.dart';
import 'package:bus_watch/domain/models/geo_point.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';

class _MockHttpClient extends Mock implements http.Client {}

void main() {
  late _MockHttpClient httpClient;
  late CurlbusApiClient client;

  setUpAll(() {
    registerFallbackValue(Uri.parse('https://example.com'));
  });

  setUp(() {
    httpClient = _MockHttpClient();
    client = CurlbusApiClient(httpClient);
  });

  void stubResponse(String body, {int statusCode = 200}) {
    when(() => httpClient.get(any(), headers: any(named: 'headers'))).thenAnswer(
      (_) async => http.Response(
        body,
        statusCode,
        headers: const {'content-type': 'application/json; charset=utf-8'},
      ),
    );
  }

  group('fetchNearbyStops', () {
    test('maps a successful response, preferring EN names and parsing numeric locations', () async {
      stubResponse('''
[
  {"code": "TA70105", "name": {"HE": "הדסה"}, "distance": 237.41, "location": {"lat": 32.08304, "lon": 34.780523}},
  {"code": "21516", "name": {"AR": "...", "EN": "Rabin Square/Ibn Gvirol", "HE": "..."}, "distance": 239.27, "location": {"lat": 32.078796, "lon": 34.781162}}
]
''');

      final stops = await client.fetchNearbyStops(
        location: const GeoPoint(latitude: 32.08, longitude: 34.78),
        radiusMeters: 300,
      );

      expect(stops, hasLength(2));
      expect(stops[0].code, 'TA70105');
      expect(stops[0].displayName, 'הדסה');
      expect(stops[0].distanceMeters, 237.41);
      expect(stops[0].location, const GeoPoint(latitude: 32.08304, longitude: 34.780523));
      expect(stops[1].code, '21516');
      expect(stops[1].displayName, 'Rabin Square/Ibn Gvirol');
    });

    test('sends a radius snapped to a value curlbus accepts', () async {
      stubResponse('[]');

      await client.fetchNearbyStops(
        location: const GeoPoint(latitude: 32.08, longitude: 34.78),
        radiusMeters: 432,
      );

      final uri = verify(() => httpClient.get(captureAny(), headers: any(named: 'headers')))
          .captured
          .single as Uri;
      expect(uri.queryParameters['radius'], '450');
    });

    test('sends the Accept header required by curlbus', () async {
      stubResponse('[]');

      await client.fetchNearbyStops(
        location: const GeoPoint(latitude: 32.08, longitude: 34.78),
        radiusMeters: 300,
      );

      final headers =
          verify(() => httpClient.get(any(), headers: captureAny(named: 'headers'))).captured.single
              as Map<String, String>;
      expect(headers['Accept'], 'application/json');
    });

    test('throws CurlbusApiException on non-200 status code', () async {
      stubResponse('error', statusCode: 500);

      expect(
        () => client.fetchNearbyStops(
          location: const GeoPoint(latitude: 32.08, longitude: 34.78),
          radiusMeters: 300,
        ),
        throwsA(isA<CurlbusApiException>()),
      );
    });

    test('throws CurlbusApiException on malformed JSON', () async {
      stubResponse('not json');

      expect(
        () => client.fetchNearbyStops(
          location: const GeoPoint(latitude: 32.08, longitude: 34.78),
          radiusMeters: 300,
        ),
        throwsA(isA<CurlbusApiException>()),
      );
    });
  });

  group('fetchStopArrivals', () {
    test('maps a successful response, parsing string-typed lat/lon in visits', () async {
      stubResponse('''
{
  "errors": null,
  "timestamp": "2026-10-04T21:53:52+03:00",
  "visits": {
    "21516": [
      {
        "line_name": "24",
        "operator_id": "15",
        "eta": "2026-10-04 22:03:00+03:00",
        "location": {"lat": "32.102783", "lon": "34.792686"},
        "static_info": {"route": {"destination": {"name": {"EN": "Carmelit Terminal/Hacarmel", "HE": "..."}}}}
      }
    ]
  }
}
''');

      final arrivals = await client.fetchStopArrivals('21516');

      expect(arrivals, hasLength(1));
      final arrival = arrivals.single;
      expect(arrival.lineName, '24');
      expect(arrival.operatorId, '15');
      expect(arrival.destinationName, 'Carmelit Terminal/Hacarmel');
      expect(arrival.eta.isAtSameMomentAs(DateTime.parse('2026-10-04 22:03:00+03:00')), isTrue);
      expect(arrival.eta.isUtc, isFalse);
      expect(arrival.vehicleLocation, const GeoPoint(latitude: 32.102783, longitude: 34.792686));
    });

    test('returns an empty list when there are no visits for the stop', () async {
      stubResponse('{"errors": null, "timestamp": "2026-10-04T21:53:52+03:00", "visits": {}}');

      final arrivals = await client.fetchStopArrivals('21516');

      expect(arrivals, isEmpty);
    });

    test('throws CurlbusApiException when the response carries an errors payload', () async {
      stubResponse('{"errors": "Unknown operator!", "timestamp": null, "visits": {}}');

      expect(() => client.fetchStopArrivals('TA70105'), throwsA(isA<CurlbusApiException>()));
    });

    test('throws CurlbusApiException on non-200 status code', () async {
      stubResponse('Unknown operator!', statusCode: 404);

      expect(() => client.fetchStopArrivals('TA70105'), throwsA(isA<CurlbusApiException>()));
    });

    test('throws CurlbusApiException on malformed JSON', () async {
      stubResponse('not json');

      expect(() => client.fetchStopArrivals('21516'), throwsA(isA<CurlbusApiException>()));
    });
  });
}
