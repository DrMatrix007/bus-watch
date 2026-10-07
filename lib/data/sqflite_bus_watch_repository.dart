import 'dart:convert';

import 'package:bus_watch/data/bus_watch_repository.dart';
import 'package:bus_watch/domain/models/bus_line.dart';
import 'package:bus_watch/domain/models/bus_stop.dart';
import 'package:bus_watch/domain/models/bus_watch.dart';
import 'package:bus_watch/domain/models/geo_point.dart';
import 'package:sqflite/sqflite.dart';

class SqfliteBusWatchRepository implements BusWatchRepository {
  SqfliteBusWatchRepository(this._db);

  final Database _db;

  static const tableName = 'bus_watches';

  static Future<void> createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE $tableName (
        id TEXT PRIMARY KEY,
        stop TEXT NOT NULL,
        line TEXT NOT NULL,
        enabled INTEGER NOT NULL,
        created_at TEXT NOT NULL,
        reminder_interval_seconds INTEGER NOT NULL DEFAULT 300
      )
    ''');
  }

  @override
  Future<List<BusWatch>> getAll() async {
    final rows = await _db.query(tableName);
    return rows.map(_watchFromRow).toList();
  }

  @override
  Future<void> add(BusWatch watch) async {
    await _db.insert(tableName, _watchToRow(watch));
  }

  @override
  Future<void> update(BusWatch watch) async {
    await _db.update(tableName, _watchToRow(watch), where: 'id = ?', whereArgs: [watch.id]);
  }

  @override
  Future<void> delete(String id) async {
    await _db.delete(tableName, where: 'id = ?', whereArgs: [id]);
  }

  Map<String, dynamic> _watchToRow(BusWatch watch) {
    return {
      'id': watch.id,
      'stop': jsonEncode(_stopToJson(watch.stop)),
      'line': jsonEncode(_lineToJson(watch.line)),
      'enabled': watch.enabled ? 1 : 0,
      'created_at': watch.createdAt.toIso8601String(),
      'reminder_interval_seconds': watch.reminderIntervalSeconds,
    };
  }

  BusWatch _watchFromRow(Map<String, Object?> row) {
    return BusWatch(
      id: row['id'] as String,
      stop: _stopFromJson(jsonDecode(row['stop'] as String) as Map<String, dynamic>),
      line: _lineFromJson(jsonDecode(row['line'] as String) as Map<String, dynamic>),
      enabled: (row['enabled'] as int) != 0,
      createdAt: DateTime.parse(row['created_at'] as String),
      reminderIntervalSeconds: row['reminder_interval_seconds'] as int? ?? 300,
    );
  }
}

Map<String, dynamic> _stopToJson(BusStop stop) {
  return {
    'id': stop.id,
    'stopCode': stop.stopCode,
    'name': stop.name,
    'city': stop.city,
    'latitude': stop.location.latitude,
    'longitude': stop.location.longitude,
  };
}

BusStop _stopFromJson(Map<String, dynamic> json) {
  return BusStop(
    id: json['id'] as String,
    stopCode: json['stopCode'] as int?,
    name: json['name'] as String,
    city: json['city'] as String?,
    location: GeoPoint(
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
    ),
  );
}

Map<String, dynamic> _lineToJson(BusLine line) {
  return {
    'lineRef': line.lineRef,
    'routeShortName': line.routeShortName,
    'routeLongName': line.routeLongName,
    'agencyName': line.agencyName,
    'operatorRef': line.operatorRef,
  };
}

BusLine _lineFromJson(Map<String, dynamic> json) {
  return BusLine(
    lineRef: json['lineRef'] as String,
    routeShortName: json['routeShortName'] as String,
    routeLongName: json['routeLongName'] as String?,
    agencyName: json['agencyName'] as String?,
    operatorRef: json['operatorRef'] as int?,
  );
}
