# bus_watch

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Configuration

The app runs with no extra setup required - map tiles work out of the box
using CARTO's free keyless basemap.

To use a CARTO account's API key for tiles, copy `dart_define.json.example`
to `dart_define.json` and fill in your `CARTO_KEY`. Then either:

- run `flutter run --dart-define-from-file=dart_define.json` from the
  terminal, or
- use the "bus_watch" launch configuration in VS Code, which is already
  wired to the same file.

`dart_define.json` is gitignored, so your real key never gets committed.
