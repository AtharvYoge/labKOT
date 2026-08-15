import 'package:flutter/foundation.dart';

import '../models/configuration/configuration_sections.dart';
import '../runtime/component_id_resolver.dart';
import 'workflow_node_templates.dart';

/// Selection target on the Workflow Builder canvas.
enum WorkflowCanvasSelection {
  none,
  node,
  edge,
}

/// In-memory Workflow Builder draft — persisted only via Studio Save →
/// [ConfigurationService] (not written directly from this controller).
///
/// Edits [WorkflowConfiguration.nodes]/[edges]. Runtime execution handlers
/// remain no-ops ([PassthroughWorkflowRuntime.execute]).
class WorkflowCanvasController extends ChangeNotifier {
  WorkflowCanvasController(
    WorkflowConfiguration source, {
    WorkflowConfiguration? draft,
  })  : _source = _clone(source),
        _draft = _clone(draft ?? source);

  WorkflowConfiguration _source;
  WorkflowConfiguration _draft;
  String? _selectedNodeId;
  String? _selectedEdgeId;
  String? _connectFromNodeId;
  int _idSeq = 0;

  WorkflowConfiguration get draft => _draft;
  WorkflowConfiguration get source => _source;
  List<WorkflowNode> get nodes => _draft.nodes;
  List<WorkflowEdge> get edges => _draft.edges;

  bool get isDirty => _draft != _source;

  String? get selectedNodeId => _selectedNodeId;
  String? get selectedEdgeId => _selectedEdgeId;
  String? get connectFromNodeId => _connectFromNodeId;

  bool get isConnecting => _connectFromNodeId != null;

  /// Component IDs currently on the draft (for palette duplicate UI).
  Set<String> get placedComponentIds => {
        for (final n in _draft.nodes) n.componentId,
      };

  /// Unique-template IDs that already have an instance on the canvas.
  Set<String> get placedUniqueIds => {
        for (final id in placedComponentIds)
          if (!WorkflowNodeTemplates.allowsDuplicates(id)) id,
      };

  WorkflowCanvasSelection get selectionKind {
    if (_selectedNodeId != null) return WorkflowCanvasSelection.node;
    if (_selectedEdgeId != null) return WorkflowCanvasSelection.edge;
    return WorkflowCanvasSelection.none;
  }

  WorkflowNode? get selectedNode {
    final id = _selectedNodeId;
    if (id == null) return null;
    for (final n in _draft.nodes) {
      if (n.id == id) return n;
    }
    return null;
  }

  WorkflowEdge? get selectedEdge {
    final id = _selectedEdgeId;
    if (id == null) return null;
    for (final e in _draft.edges) {
      if (e.id == id) return e;
    }
    return null;
  }

  int countOf(String componentId) {
    final canonical = ComponentIdResolver.canonicalize(componentId.trim());
    return _draft.nodes.where((n) => n.componentId == canonical).length;
  }

  bool containsComponent(String componentId) => countOf(componentId) > 0;

  /// Duplicate rules: unique templates (start/end) may appear once; others freely.
  bool canAdd(String componentId) {
    final canonical = ComponentIdResolver.canonicalize(componentId.trim());
    if (canonical.isEmpty || !canonical.startsWith('workflow.')) return false;
    final template = WorkflowNodeTemplates.forComponentId(canonical);
    if (template.allowsDuplicates) return true;
    return !containsComponent(canonical);
  }

  void reset(WorkflowConfiguration source) {
    _source = _clone(source);
    _draft = _clone(source);
    _selectedNodeId = null;
    _selectedEdgeId = null;
    _connectFromNodeId = null;
    notifyListeners();
  }

  void clearSelection() {
    if (_selectedNodeId == null &&
        _selectedEdgeId == null &&
        _connectFromNodeId == null) {
      return;
    }
    _selectedNodeId = null;
    _selectedEdgeId = null;
    _connectFromNodeId = null;
    notifyListeners();
  }

  void selectNode(String? id) {
    if (id != null && !_hasNode(id)) id = null;
    if (_selectedNodeId == id &&
        _selectedEdgeId == null &&
        _connectFromNodeId == null) {
      return;
    }
    _selectedNodeId = id;
    _selectedEdgeId = null;
    notifyListeners();
  }

  void selectEdge(String? id) {
    if (id != null && !_hasEdge(id)) id = null;
    if (_selectedEdgeId == id &&
        _selectedNodeId == null &&
        _connectFromNodeId == null) {
      return;
    }
    _selectedEdgeId = id;
    _selectedNodeId = null;
    _connectFromNodeId = null;
    notifyListeners();
  }

  /// Adds a registry component using [WorkflowNodeTemplates] default props.
  ///
  /// Returns null when [canAdd] is false (unknown ID or unique duplicate).
  String? addNode(String componentId, {double? x, double? y}) {
    if (!canAdd(componentId)) return null;
    final canonical = ComponentIdResolver.canonicalize(componentId.trim());
    final template = WorkflowNodeTemplates.forComponentId(canonical);
    final id = _nextNodeId(canonical);
    final index = _draft.nodes.length;
    final node = WorkflowNode(
      id: id,
      componentId: canonical,
      x: x ?? (48 + (index % 4) * 28.0),
      y: y ?? (48 + index * 96.0),
      enabled: true,
      props: Map<String, dynamic>.from(template.defaultProps),
    );
    _draft = _draft.copyWith(nodes: [..._draft.nodes, node]);
    _selectedNodeId = id;
    _selectedEdgeId = null;
    _connectFromNodeId = null;
    notifyListeners();
    return id;
  }

  /// Removes the first node with [componentId] (palette "remove" for uniques).
  bool removeByComponentId(String componentId) {
    final canonical = ComponentIdResolver.canonicalize(componentId.trim());
    final i = _draft.nodes.indexWhere((n) => n.componentId == canonical);
    if (i < 0) return false;
    removeNode(_draft.nodes[i].id);
    return true;
  }

  void moveNode(String id, double x, double y) {
    final i = _indexOfNode(id);
    if (i < 0) return;
    final next = List<WorkflowNode>.from(_draft.nodes);
    next[i] = next[i].copyWith(x: x.clamp(0, 4000), y: y.clamp(0, 4000));
    _draft = _draft.copyWith(nodes: next);
    notifyListeners();
  }

  void setNodeEnabled(bool enabled) {
    final id = _selectedNodeId;
    if (id == null) return;
    final i = _indexOfNode(id);
    if (i < 0) return;
    final next = List<WorkflowNode>.from(_draft.nodes);
    next[i] = next[i].copyWith(enabled: enabled);
    _draft = _draft.copyWith(nodes: next);
    notifyListeners();
  }

  /// Studio display name (stored under [WorkflowNodeTemplates.displayNameKey]).
  void setDisplayName(String? name) {
    setNodeProp(WorkflowNodeTemplates.displayNameKey, name);
  }

  /// Moves the selected node to absolute canvas coordinates.
  void setSelectedPosition({required double x, required double y}) {
    final id = _selectedNodeId;
    if (id == null) return;
    moveNode(id, x, y);
  }

  void setNodeProp(String key, String? value) {
    final id = _selectedNodeId;
    if (id == null) return;
    final i = _indexOfNode(id);
    if (i < 0) return;
    final node = _draft.nodes[i];
    final props = Map<String, dynamic>.from(node.props);
    final trimmed = value?.trim() ?? '';
    final templateKeys =
        WorkflowNodeTemplates.forComponentId(node.componentId).defaultProps.keys;

    if (key == WorkflowNodeTemplates.displayNameKey) {
      if (trimmed.isEmpty) {
        props.remove(key);
      } else {
        props[key] = trimmed;
      }
    } else if (trimmed.isEmpty && !templateKeys.contains(key)) {
      props.remove(key);
    } else {
      // Keep empty string for known template fields (e.g. expression).
      props[key] = trimmed;
    }

    final next = List<WorkflowNode>.from(_draft.nodes);
    next[i] = next[i].copyWith(props: props);
    _draft = _draft.copyWith(nodes: next);
    notifyListeners();
  }

  /// Restores selected node template props to defaults (keeps displayName).
  void resetSelectedToTemplate() {
    final id = _selectedNodeId;
    if (id == null) return;
    final i = _indexOfNode(id);
    if (i < 0) return;
    final node = _draft.nodes[i];
    final defaults =
        WorkflowNodeTemplates.defaultProps(node.componentId);
    final displayName =
        WorkflowNodeTemplates.displayNameOf(node.props);
    final props = Map<String, dynamic>.from(defaults);
    if (displayName != null) {
      props[WorkflowNodeTemplates.displayNameKey] = displayName;
    }
    final next = List<WorkflowNode>.from(_draft.nodes);
    next[i] = next[i].copyWith(props: props);
    _draft = _draft.copyWith(nodes: next);
    notifyListeners();
  }

  /// Validation messages for the current selection (draft-only).
  List<String> get selectionValidationIssues {
    final node = selectedNode;
    if (node != null) {
      return WorkflowNodeTemplates.validateNode(
        componentId: node.componentId,
        enabled: node.enabled,
        x: node.x,
        y: node.y,
        props: node.props,
      );
    }
    final edge = selectedEdge;
    if (edge != null) {
      return WorkflowNodeTemplates.validateEdge(
        fromNodeId: edge.fromNodeId,
        toNodeId: edge.toNodeId,
        nodeIds: {for (final n in _draft.nodes) n.id},
      );
    }
    return const [];
  }

  bool get selectionIsValid => selectionValidationIssues.isEmpty;

  void beginConnect([String? fromNodeId]) {
    final from = fromNodeId ?? _selectedNodeId;
    if (from == null || !_hasNode(from)) return;
    _connectFromNodeId = from;
    _selectedNodeId = from;
    _selectedEdgeId = null;
    notifyListeners();
  }

  void cancelConnect() {
    if (_connectFromNodeId == null) return;
    _connectFromNodeId = null;
    notifyListeners();
  }

  /// Completes an edge from [connectFromNodeId] to [toNodeId].
  bool completeConnect(String toNodeId) {
    final from = _connectFromNodeId;
    _connectFromNodeId = null;
    if (from == null || from == toNodeId) {
      notifyListeners();
      return false;
    }
    if (!_hasNode(from) || !_hasNode(toNodeId)) {
      notifyListeners();
      return false;
    }
    if (_hasEdgeBetween(from, toNodeId)) {
      _selectedNodeId = toNodeId;
      notifyListeners();
      return false;
    }
    final edgeId = 'e_${from}_${toNodeId}_$_idSeq';
    _idSeq++;
    final edge = WorkflowEdge(
      id: edgeId,
      fromNodeId: from,
      toNodeId: toNodeId,
    );
    _draft = _draft.copyWith(edges: [..._draft.edges, edge]);
    _selectedEdgeId = edgeId;
    _selectedNodeId = null;
    notifyListeners();
    return true;
  }

  void setEdgeLabel(String? label) {
    final id = _selectedEdgeId;
    if (id == null) return;
    final i = _indexOfEdge(id);
    if (i < 0) return;
    final next = List<WorkflowEdge>.from(_draft.edges);
    final trimmed = label?.trim() ?? '';
    next[i] = next[i].copyWith(
      label: trimmed.isEmpty ? null : trimmed,
      clearLabel: trimmed.isEmpty,
    );
    _draft = _draft.copyWith(edges: next);
    notifyListeners();
  }

  void removeSelected() {
    if (_selectedNodeId != null) {
      removeNode(_selectedNodeId!);
      return;
    }
    if (_selectedEdgeId != null) {
      removeEdge(_selectedEdgeId!);
    }
  }

  void removeNode(String id) {
    if (!_hasNode(id)) return;
    final nextNodes =
        _draft.nodes.where((n) => n.id != id).toList(growable: false);
    final nextEdges = _draft.edges
        .where((e) => e.fromNodeId != id && e.toNodeId != id)
        .toList(growable: false);
    _draft = _draft.copyWith(nodes: nextNodes, edges: nextEdges);
    if (_selectedNodeId == id) _selectedNodeId = null;
    if (_connectFromNodeId == id) _connectFromNodeId = null;
    if (_selectedEdgeId != null &&
        !_draft.edges.any((e) => e.id == _selectedEdgeId)) {
      _selectedEdgeId = null;
    }
    notifyListeners();
  }

  void removeEdge(String id) {
    if (!_hasEdge(id)) return;
    _draft = _draft.copyWith(
      edges: _draft.edges.where((e) => e.id != id).toList(growable: false),
    );
    if (_selectedEdgeId == id) _selectedEdgeId = null;
    notifyListeners();
  }

  /// Kitchen station catalog (workflow metadata) — assigned to printers via
  /// [SavedPrinter.stationId]; does not change [KitchenPrintRouter].
  List<KitchenStation> get kitchenStations => _draft.kitchenStations;

  void setKitchenStations(List<KitchenStation> stations) {
    _draft = _draft.withKitchenStations(stations);
    notifyListeners();
  }

  void upsertKitchenStation(KitchenStation station) {
    _draft = _draft.upsertKitchenStation(station);
    notifyListeners();
  }

  void removeKitchenStation(String id) {
    _draft = _draft.removeKitchenStation(id);
    notifyListeners();
  }

  /// Handles a canvas tap on [nodeId] (connect or select).
  void onNodeTapped(String nodeId) {
    if (_connectFromNodeId != null) {
      if (_connectFromNodeId == nodeId) {
        cancelConnect();
        return;
      }
      completeConnect(nodeId);
      return;
    }
    selectNode(nodeId);
  }

  bool _hasNode(String id) => _draft.nodes.any((n) => n.id == id);
  bool _hasEdge(String id) => _draft.edges.any((e) => e.id == id);

  bool _hasEdgeBetween(String from, String to) {
    return _draft.edges.any((e) => e.fromNodeId == from && e.toNodeId == to);
  }

  int _indexOfNode(String id) => _draft.nodes.indexWhere((n) => n.id == id);
  int _indexOfEdge(String id) => _draft.edges.indexWhere((e) => e.id == id);

  String _nextNodeId(String componentId) {
    _idSeq++;
    final short = componentId.startsWith('workflow.')
        ? componentId.substring('workflow.'.length)
        : componentId;
    final base = 'n_${short}_$_idSeq';
    if (!_hasNode(base)) return base;
    return '${base}_${DateTime.now().microsecondsSinceEpoch}';
  }

  static WorkflowConfiguration _clone(WorkflowConfiguration source) {
    return WorkflowConfiguration(
      version: source.version,
      nodes: [
        for (final n in source.nodes)
          WorkflowNode(
            id: n.id,
            componentId: n.componentId,
            x: n.x,
            y: n.y,
            enabled: n.enabled,
            props: Map<String, dynamic>.from(n.props),
          ),
      ],
      edges: [
        for (final e in source.edges)
          WorkflowEdge(
            id: e.id,
            fromNodeId: e.fromNodeId,
            toNodeId: e.toNodeId,
            label: e.label,
          ),
      ],
      metadata: Map<String, dynamic>.from(source.metadata),
    );
  }
}
