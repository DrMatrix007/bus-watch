import 'package:bus_watch/domain/models/bus_line.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BusLine', () {
    test('equality is based on all fields', () {
      const a = BusLine(
        lineRef: '1',
        routeShortName: '5',
        routeLongName: 'Central Station - Port',
        agencyName: 'Dan',
        operatorRef: 5,
      );
      const b = BusLine(
        lineRef: '1',
        routeShortName: '5',
        routeLongName: 'Central Station - Port',
        agencyName: 'Dan',
        operatorRef: 5,
      );
      const c = BusLine(
        lineRef: '2',
        routeShortName: '5',
        routeLongName: 'Central Station - Port',
        agencyName: 'Dan',
        operatorRef: 5,
      );

      expect(a, equals(b));
      expect(a, isNot(equals(c)));
    });

    test('supports null optional fields', () {
      const line = BusLine(
        lineRef: '1',
        routeShortName: '5',
        routeLongName: null,
        agencyName: null,
        operatorRef: null,
      );

      expect(line.routeLongName, isNull);
      expect(line.agencyName, isNull);
      expect(line.operatorRef, isNull);
    });
  });
}
