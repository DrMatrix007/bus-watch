import 'package:bus_watch/data/stride_api_client.dart';
import 'package:bus_watch/domain/models/bus_line.dart';
import 'package:bus_watch/domain/models/bus_stop.dart';
import 'package:bus_watch/domain/models/geo_point.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';

class _MockHttpClient extends Mock implements http.Client {}

void main() {
  late _MockHttpClient httpClient;
  late StrideApiClient client;

  setUpAll(() {
    registerFallbackValue(Uri.parse('https://example.com'));
  });

  setUp(() {
    httpClient = _MockHttpClient();
    client = StrideApiClient(httpClient);
  });

  group('searchStopsByName', () {
    const stopsResponse = '''
[
  {
    "id": 1,
    "date": "2026-01-01",
    "code": 12345,
    "lat": 32.0853,
    "lon": 34.7818,
    "name": "Rabin Square",
    "city": "Tel Aviv-Yafo"
  },
  {
    "id": 2,
    "date": "2026-01-01",
    "code": 54321,
    "lat": 32.08,
    "lon": 34.78,
    "name": "Dizengoff Center",
    "city": "Tel Aviv-Yafo"
  }
]
''';

    test('filters the fetched stops by a case-insensitive name match', () async {
      when(() => httpClient.get(any())).thenAnswer((_) async => http.Response(stopsResponse, 200));

      final stops = await client.searchStopsByName('rabin');

      expect(
        stops,
        equals([
          const BusStop(
            id: '1',
            stopCode: 12345,
            name: 'Rabin Square',
            city: 'Tel Aviv-Yafo',
            location: GeoPoint(latitude: 32.0853, longitude: 34.7818),
          ),
        ]),
      );
    });

    test('requests the gtfs_stops list scoped to today', () async {
      when(() => httpClient.get(any())).thenAnswer((_) async => http.Response(stopsResponse, 200));

      await client.searchStopsByName('rabin');

      final uri = verify(() => httpClient.get(captureAny())).captured.single as Uri;
      final today = DateTime.now().toIso8601String().substring(0, 10);
      expect(uri.path, '/gtfs_stops/list');
      expect(uri.queryParameters['date_from'], today);
      expect(uri.queryParameters['date_to'], today);
    });

    test('only fetches once across repeated searches', () async {
      when(() => httpClient.get(any())).thenAnswer((_) async => http.Response(stopsResponse, 200));

      await client.searchStopsByName('rabin');
      await client.searchStopsByName('dizengoff');

      verify(() => httpClient.get(any())).called(1);
    });

    test('throws StrideApiException on non-200 status code', () async {
      when(() => httpClient.get(any())).thenAnswer((_) async => http.Response('error', 500));

      expect(() => client.searchStopsByName('rabin'), throwsA(isA<StrideApiException>()));
    });

    test('throws StrideApiException on malformed JSON', () async {
      when(() => httpClient.get(any())).thenAnswer((_) async => http.Response('not json', 200));

      expect(() => client.searchStopsByName('rabin'), throwsA(isA<StrideApiException>()));
    });

    test('returns an empty list when nothing matches the query', () async {
      when(() => httpClient.get(any())).thenAnswer((_) async => http.Response(stopsResponse, 200));

      final stops = await client.searchStopsByName('no such stop');

      expect(stops, isEmpty);
    });
  });

  group('findLinesServingStop', () {
    test('maps a successful response to a deduped BusLine list', () async {
      when(() => httpClient.get(any())).thenAnswer(
        (_) async => http.Response('''
[
  {
    "gtfs_ride__gtfs_route_id": 1, "gtfs_stop__code": 21516,
    "gtfs_route__line_ref": 2365, "gtfs_route__operator_ref": 15,
    "gtfs_route__route_short_name": "24", "gtfs_route__route_long_name": "Kadma<->Carmelit",
    "gtfs_route__agency_name": "Metropoline"
  },
  {
    "gtfs_ride__gtfs_route_id": 2, "gtfs_stop__code": 21516,
    "gtfs_route__line_ref": 2365, "gtfs_route__operator_ref": 15,
    "gtfs_route__route_short_name": "24", "gtfs_route__route_long_name": "Kadma<->Carmelit",
    "gtfs_route__agency_name": "Metropoline"
  }
]
''', 200),
      );

      final lines = await client.findLinesServingStop(stopCode: '21516', date: DateTime(2026, 1, 1));

      expect(
        lines,
        equals([
          const BusLine(
            lineRef: '2365',
            routeShortName: '24',
            routeLongName: 'Kadma<->Carmelit',
            agencyName: 'Metropoline',
            operatorRef: 15,
          ),
        ]),
      );
    });

    test('keeps lines with the same number from different operators as distinct entries', () async {
      when(() => httpClient.get(any())).thenAnswer(
        (_) async => http.Response('''
[
  {
    "gtfs_ride__gtfs_route_id": 1, "gtfs_stop__code": 40001,
    "gtfs_route__line_ref": 1001, "gtfs_route__operator_ref": 15,
    "gtfs_route__route_short_name": "501", "gtfs_route__route_long_name": "Raanana local",
    "gtfs_route__agency_name": "Metropoline"
  },
  {
    "gtfs_ride__gtfs_route_id": 2, "gtfs_stop__code": 40001,
    "gtfs_route__line_ref": 1002, "gtfs_route__operator_ref": 5,
    "gtfs_route__route_short_name": "501", "gtfs_route__route_long_name": "Raanana express",
    "gtfs_route__agency_name": "Dan"
  }
]
''', 200),
      );

      final lines = await client.findLinesServingStop(stopCode: '40001', date: DateTime(2026, 1, 1));

      expect(lines, hasLength(2));
      expect(lines.map((l) => l.operatorRef), containsAll([15, 5]));
      expect(lines.every((l) => l.routeShortName == '501'), isTrue);
    });

    test('requests the gtfs_ride_stops list scoped to the given stop code and date', () async {
      when(() => httpClient.get(any())).thenAnswer((_) async => http.Response('[]', 200));

      await client.findLinesServingStop(stopCode: '21516', date: DateTime(2026, 3, 15));

      final uri = verify(() => httpClient.get(captureAny())).captured.single as Uri;
      expect(uri.path, '/gtfs_ride_stops/list');
      expect(uri.queryParameters['gtfs_stop__code'], '21516');
      expect(uri.queryParameters['gtfs_stop__date_from'], '2026-03-15');
      expect(uri.queryParameters['gtfs_stop__date_to'], '2026-03-15');
    });

    test('throws StrideApiException on non-200 status code', () async {
      when(() => httpClient.get(any())).thenAnswer((_) async => http.Response('error', 404));

      expect(
        () => client.findLinesServingStop(stopCode: '21516', date: DateTime(2026, 1, 1)),
        throwsA(isA<StrideApiException>()),
      );
    });

    test('throws StrideApiException on malformed JSON', () async {
      when(() => httpClient.get(any())).thenAnswer((_) async => http.Response('{broken', 200));

      expect(
        () => client.findLinesServingStop(stopCode: '21516', date: DateTime(2026, 1, 1)),
        throwsA(isA<StrideApiException>()),
      );
    });

    test('returns an empty list when nothing serves this stop', () async {
      when(() => httpClient.get(any())).thenAnswer((_) async => http.Response('[]', 200));

      final lines = await client.findLinesServingStop(stopCode: '21516', date: DateTime(2026, 1, 1));

      expect(lines, isEmpty);
    });
  });

  group('fetchLiveVehiclePositions', () {
    test('maps a successful response to GeoPoint list', () async {
      when(() => httpClient.get(any())).thenAnswer(
        (_) async => http.Response('''
[
  {
    "id": 1,
    "siri_snapshot_id": 2,
    "siri_ride_stop_id": 3,
    "recorded_at_time": "2026-01-01T08:00:00Z",
    "lon": 34.7818,
    "lat": 32.0853,
    "bearing": 90,
    "velocity": 40,
    "distance_from_journey_start": 100,
    "distance_from_siri_ride_stop_meters": 50
  }
]
''', 200),
      );

      final positions = await client.fetchLiveVehiclePositions(
        lineRef: '17320',
        operatorRef: '5',
        since: DateTime.utc(2026, 1, 1, 7, 0, 0),
      );

      expect(positions, equals([const GeoPoint(latitude: 32.0853, longitude: 34.7818)]));
    });

    test('throws StrideApiException on non-200 status code', () async {
      when(() => httpClient.get(any())).thenAnswer((_) async => http.Response('error', 503));

      expect(
        () => client.fetchLiveVehiclePositions(
          lineRef: '17320',
          operatorRef: '5',
          since: DateTime.utc(2026, 1, 1),
        ),
        throwsA(isA<StrideApiException>()),
      );
    });

    test('throws StrideApiException on malformed JSON', () async {
      when(() => httpClient.get(any())).thenAnswer((_) async => http.Response('null', 200));

      expect(
        () => client.fetchLiveVehiclePositions(
          lineRef: '17320',
          operatorRef: '5',
          since: DateTime.utc(2026, 1, 1),
        ),
        throwsA(isA<StrideApiException>()),
      );
    });

    test('returns an empty list for an empty array response', () async {
      when(() => httpClient.get(any())).thenAnswer((_) async => http.Response('[]', 200));

      final positions = await client.fetchLiveVehiclePositions(
        lineRef: '17320',
        operatorRef: '5',
        since: DateTime.utc(2026, 1, 1),
      );

      expect(positions, isEmpty);
    });
  });
}
