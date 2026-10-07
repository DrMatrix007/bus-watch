import 'package:bus_watch/domain/models/bus_watch.dart';

abstract class BusWatchRepository {
  Future<List<BusWatch>> getAll();
  Future<void> add(BusWatch watch);
  Future<void> update(BusWatch watch);
  Future<void> delete(String id);
}
