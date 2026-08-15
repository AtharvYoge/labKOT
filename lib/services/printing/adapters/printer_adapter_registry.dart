import 'printer_adapter.dart';

/// Session registry of [PrinterAdapter] instances keyed by printer id.
class PrinterAdapterRegistry {
  final Map<String, PrinterAdapter> _byId = {};

  Iterable<PrinterAdapter> get all => _byId.values;

  int get length => _byId.length;

  bool contains(String id) => _byId.containsKey(id);

  PrinterAdapter? operator [](String id) => _byId[id];

  void register(PrinterAdapter adapter) {
    _byId[adapter.id] = adapter;
  }

  PrinterAdapter putIfAbsent(
    String id,
    PrinterAdapter Function() create,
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
