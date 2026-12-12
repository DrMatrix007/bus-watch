import 'dart:convert';

import 'package:bus_watch/data/favorites_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockHttpClient extends Mock implements http.Client {}

void main() {
  const baseUrl = 'http://sync.test';
  const code = 'k7m2p9x4qr';

  late _MockHttpClient httpClient;

  setUpAll(() {
    registerFallbackValue(Uri.parse('https://example.com'));
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    httpClient = _MockHttpClient();
    when(
      () => httpClient.put(
        any(),
        headers: any(named: 'headers'),
        body: any(named: 'body'),
      ),
    ).thenAnswer((_) async => http.Response('', 200));
  });

  Future<FavoritesStore> newStore() async => FavoritesStore(
    await SharedPreferences.getInstance(),
    httpClient,
    baseUrl: baseUrl,
  );

  Future<FavoritesStore> pairedStore() async {
    final store = await newStore();
    expect(await store.pair(code), isTrue);
    clearInteractions(httpClient);
    return store;
  }

  test('toggle saves locally and PUTs the whole list once paired, and empty list when toggled off', () async {
    final store = await pairedStore();

    expect(await store.toggle((id: '1', name: 'One')), isTrue);
    expect(await store.toggle((id: '2', name: 'Two')), isTrue);

    final captured = verify(
      () => httpClient.put(
        captureAny(),
        headers: any(named: 'headers'),
        body: captureAny(named: 'body'),
      ),
    ).captured;
    final lastUri = captured[captured.length - 2] as Uri;
    final lastBody =
        jsonDecode(captured.last as String) as Map<String, dynamic>;
    expect(lastUri.toString(), '$baseUrl/favorites?code=$code');
    expect(lastBody['favorites'], [
      {'id': '1', 'name': 'One'},
      {'id': '2', 'name': 'Two'},
    ]);
    expect(store.contains('1'), isTrue);

    final prefs = await SharedPreferences.getInstance();
    expect(jsonDecode(prefs.getString('favorites')!), hasLength(2));

    clearInteractions(httpClient);
    await store.toggle((id: '1', name: 'One'));
    await store.toggle((id: '2', name: 'Two'));

    final offCaptured = verify(
      () => httpClient.put(
        any(),
        headers: any(named: 'headers'),
        body: captureAny(named: 'body'),
      ),
    ).captured;
    expect(jsonDecode(offCaptured.last as String), {'favorites': []});
    expect(store.contains('1'), isFalse);
  });

  test('push truncates names to 80 characters', () async {
    final store = await pairedStore();

    await store.toggle((id: '1', name: 'x' * 100));

    final captured = verify(
      () => httpClient.put(
        any(),
        headers: any(named: 'headers'),
        body: captureAny(named: 'body'),
      ),
    ).captured;
    expect(jsonDecode(captured.last as String), {
      'favorites': [
        {'id': '1', 'name': 'x' * 80},
      ],
    });
  });

  test('makes no HTTP requests before pairing', () async {
    final store = await newStore();

    await store.toggle((id: '1', name: 'One'));
    await store.toggle((id: '1', name: 'One'));
    await store.push();

    expect(store.pairCode, isNull);
    verifyNever(
      () => httpClient.put(
        any(),
        headers: any(named: 'headers'),
        body: any(named: 'body'),
      ),
    );
    verifyZeroInteractions(httpClient);
  });

  test('pair normalizes dashed and spaced mixed-case codes, PUTs, and persists across stores', () async {
    for (final input in ['K7M2P-9X4QR', ' k7m2p 9x4qr ']) {
      SharedPreferences.setMockInitialValues({});
      clearInteractions(httpClient);
      final store = await newStore();
      store.load();
      await store.toggle((id: '1', name: 'One'));

      expect(await store.pair(input), isTrue);

      expect(store.pairCode, code);
      verify(
        () => httpClient.put(
          any(),
          headers: any(named: 'headers'),
          body: any(named: 'body'),
        ),
      ).called(1);

      final reopened = await newStore();
      reopened.load();
      expect(reopened.pairCode, code);
      expect(reopened.contains('1'), isTrue);
    }
  });

  test('pair rejects wrong-length codes and codes with ambiguous characters without saving or sending', () async {
    final store = await newStore();

    for (final input in [
      'k7m2p9x4q',
      'k7m2p9x4q0',
      'k7m2p9x4q1',
      'k7m2p9x4qi',
      'k7m2p9x4ql',
      'k7m2p9x4qo',
    ]) {
      expect(await store.pair(input), isFalse, reason: input);
    }

    expect(store.pairCode, isNull);
    verifyZeroInteractions(httpClient);
  });

  test('toggle rejects an 11th favorite without sending a PUT', () async {
    final store = await pairedStore();
    for (var i = 0; i < 10; i++) {
      expect(await store.toggle((id: '$i', name: 'Stop $i')), isTrue);
    }
    clearInteractions(httpClient);

    expect(await store.toggle((id: '10', name: 'Stop 10')), isFalse);

    expect(store.contains('10'), isFalse);
    verifyZeroInteractions(httpClient);
  });

  test('push failures from a thrown error or a 500 are ignored and local state is kept', () async {
    final store = await pairedStore();

    when(
      () => httpClient.put(
        any(),
        headers: any(named: 'headers'),
        body: any(named: 'body'),
      ),
    ).thenThrow(Exception('offline'));
    expect(await store.toggle((id: '1', name: 'One')), isTrue);
    expect(store.contains('1'), isTrue);

    when(
      () => httpClient.put(
        any(),
        headers: any(named: 'headers'),
        body: any(named: 'body'),
      ),
    ).thenAnswer((_) async => http.Response('boom', 500));
    expect(await store.toggle((id: '2', name: 'Two')), isTrue);
    expect(store.contains('2'), isTrue);

    final prefs = await SharedPreferences.getInstance();
    expect(jsonDecode(prefs.getString('favorites')!), hasLength(2));
  });
}
