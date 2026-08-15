import 'quikot_device_adapter.dart';

/// Session registry of [QuikotDeviceAdapter] instances keyed by device id.
class QuikotDeviceAdapterRegistry {
  final Map<String, QuikotDeviceAdapter> _byId = {};

  Iterable<QuikotDeviceAdapter> get all => _byId.values;

  int get length => _byId.length;

  bool contains(String id) => _byId.containsKey(id);

  QuikotDeviceAdapter? operator [](String id) => _byId[id];

  void register(QuikotDeviceAdapter adapter) {
    _byId[adapter.id] = adapter;
  }

  QuikotDeviceAdapter putIfAbsent(
    String id,
    QuikotDeviceAdapter Function() create,
  ) {
    final existing = _byId[id];
    if (existing != null) return existing;
    final created = create();
    _byId[id] = created;
    return created;
  }

  void unregister(String id) => _byId.remove(id);

  void clear() => _byId.clear();
}
