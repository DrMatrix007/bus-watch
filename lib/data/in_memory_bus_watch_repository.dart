import 'package:bus_watch/data/bus_watch_repository.dart';
import 'package:bus_watch/domain/models/bus_watch.dart';

class InMemoryBusWatchRepository implements BusWatchRepository {
  final Map<String, BusWatch> _watches = {};

  @override
  Future<List<BusWatch>> getAll() async => _watches.values.toList();

  @override
  Future<void> add(BusWatch watch) async {
    _watches[watch.id] = watch;
  }

  @override
  Future<void> update(BusWatch watch) async {
    _watches[watch.id] = watch;
  }

  @override
  Future<void> delete(String id) async {
    _watches.remove(id);
  }
}
