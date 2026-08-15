import '../../models/configuration/configuration_sections.dart';
import '../../studio/component_registry.dart';
import '../component_id_resolver.dart';
import '../render_context.dart';

/// One resolved node in a [WorkflowExecutionGraph].
///
/// [componentId] is a canonical Component Registry ID (e.g. `workflow.notify`).
class WorkflowExecutionNode {
  const WorkflowExecutionNode({
    required this.id,
    required this.componentId,
    this.props = const {},
    this.outboundEdgeIds = const [],
  });

  /// Instance id from [WorkflowNode.id].
  final String id;

  /// Canonical registry ID from [WorkflowNode.componentId].
  final String componentId;

  final Map<String, dynamic> props;

  /// Edge ids leaving this node (subset of [WorkflowExecutionGraph.edges]).
  final List<String> outboundEdgeIds;
}

/// One resolved directed edge in a [WorkflowExecutionGraph].
class WorkflowExecutionEdge {
  const WorkflowExecutionEdge({
    required this.id,
    required this.fromNodeId,
    required this.toNodeId,
    this.label,
  });

  final String id;
  final String fromNodeId;
  final String toNodeId;
  final String? label;
}

/// Registry-resolved execution graph derived from [WorkflowConfiguration].
///
/// Built by [WorkflowRuntime.resolve]. Handlers are not invoked yet —
/// [WorkflowRuntime.execute] remains a no-op.
class WorkflowExecutionGraph {
  const WorkflowExecutionGraph({
    required this.nodes,
    required this.edges,
    required this.entryNodeIds,
    required this.orderedNodeIds,
  });

  static const empty = WorkflowExecutionGraph(
    nodes: {},
    edges: {},
    entryNodeIds: [],
    orderedNodeIds: [],
  );

  /// Instance id → resolved node.
  final Map<String, WorkflowExecutionNode> nodes;

  /// Edge id → resolved edge.
  final Map<String, WorkflowExecutionEdge> edges;

  /// Nodes with no inbound edges among the resolved set (or `workflow.start`).
  final List<String> entryNodeIds;

  /// Topological order of node ids (stable fallback: config order).
  final List<String> orderedNodeIds;

  bool get isEmpty => nodes.isEmpty;

  /// Nodes in [orderedNodeIds] order.
  List<WorkflowExecutionNode> get orderedNodes {
    return [
      for (final id in orderedNodeIds)
        if (nodes.containsKey(id)) nodes[id]!,
    ];
  }
}

/// Linear projection of a resolved graph node (API for list-style callers).
class WorkflowStep {
  const WorkflowStep({
    required this.id,
    required this.componentId,
    this.props = const {},
  });

  final String id;
  final String componentId;
  final Map<String, dynamic> props;
}

/// Workflow surface runtime — Configuration graph → execution graph.
///
/// Consumes [WorkflowConfiguration.nodes]/[edges] directly. Does not invent a
/// parallel renderer or service; registry resolution mirrors [DashboardRuntime].
abstract class WorkflowRuntime {
  /// Resolves registry components into an execution graph (no side effects).
  WorkflowExecutionGraph resolve(WorkflowConfiguration config);

  /// Ordered steps from [resolve] (topological order).
  List<WorkflowStep> parse(WorkflowConfiguration config);

  /// Executes a workflow against [context].
  ///
  /// Current implementations resolve the graph then return (handlers no-op).
  Future<void> execute(RenderContext context, WorkflowConfiguration config);
}

/// Default runtime: resolve graph from config; execution handlers are no-ops.
class PassthroughWorkflowRuntime implements WorkflowRuntime {
  const PassthroughWorkflowRuntime();

  @override
  WorkflowExecutionGraph resolve(WorkflowConfiguration config) {
    final resolvedNodes = <String, WorkflowExecutionNode>{};
    // Preserve first-seen config order for stable topo fallback.
    final orderHint = <String>[];

    for (final raw in config.nodes) {
      if (!raw.enabled || raw.id.isEmpty) continue;
      if (resolvedNodes.containsKey(raw.id)) continue;

      final componentId = ComponentIdResolver.canonicalize(raw.componentId);
      if (componentId.isEmpty) continue;
      // Unknown catalog IDs are skipped (fail gracefully) — same as dashboard.
      if (ComponentRegistry.find(componentId) == null) continue;

      resolvedNodes[raw.id] = WorkflowExecutionNode(
        id: raw.id,
        componentId: componentId,
        props: Map<String, dynamic>.from(raw.props),
      );
      orderHint.add(raw.id);
    }

    if (resolvedNodes.isEmpty) return WorkflowExecutionGraph.empty;

    final resolvedEdges = <String, WorkflowExecutionEdge>{};
    final outbound = <String, List<String>>{
      for (final id in resolvedNodes.keys) id: <String>[],
    };
    final inboundCount = <String, int>{
      for (final id in resolvedNodes.keys) id: 0,
    };

    for (final edge in config.edges) {
      if (edge.id.isEmpty) continue;
      if (!resolvedNodes.containsKey(edge.fromNodeId)) continue;
      if (!resolvedNodes.containsKey(edge.toNodeId)) continue;
      if (resolvedEdges.containsKey(edge.id)) continue;

      resolvedEdges[edge.id] = WorkflowExecutionEdge(
        id: edge.id,
        fromNodeId: edge.fromNodeId,
        toNodeId: edge.toNodeId,
        label: edge.label,
      );
      outbound[edge.fromNodeId]!.add(edge.id);
      inboundCount[edge.toNodeId] = inboundCount[edge.toNodeId]! + 1;
    }

    final nodes = <String, WorkflowExecutionNode>{
      for (final entry in resolvedNodes.entries)
        entry.key: WorkflowExecutionNode(
          id: entry.value.id,
          componentId: entry.value.componentId,
          props: entry.value.props,
          outboundEdgeIds: List<String>.unmodifiable(outbound[entry.key]!),
        ),
    };

    final entryNodeIds = _entryNodeIds(nodes, inboundCount);
    final orderedNodeIds = _topologicalOrder(
      nodes: nodes,
      edges: resolvedEdges,
      outbound: outbound,
      inboundCount: inboundCount,
      entryNodeIds: entryNodeIds,
      orderHint: orderHint,
    );

    return WorkflowExecutionGraph(
      nodes: Map.unmodifiable(nodes),
      edges: Map.unmodifiable(resolvedEdges),
      entryNodeIds: List.unmodifiable(entryNodeIds),
      orderedNodeIds: List.unmodifiable(orderedNodeIds),
    );
  }

  @override
  List<WorkflowStep> parse(WorkflowConfiguration config) {
    final graph = resolve(config);
    return [
      for (final node in graph.orderedNodes)
        WorkflowStep(
          id: node.id,
          componentId: node.componentId,
          props: node.props,
        ),
    ];
  }

  @override
  Future<void> execute(
    RenderContext context,
    WorkflowConfiguration config,
  ) async {
    // Resolve validates wiring; step handlers are intentionally no-ops.
    resolve(config);
  }

  /// Prefer `workflow.start` nodes, else nodes with zero inbound edges.
  static List<String> _entryNodeIds(
    Map<String, WorkflowExecutionNode> nodes,
    Map<String, int> inboundCount,
  ) {
    final starts = [
      for (final n in nodes.values)
        if (n.componentId == 'workflow.start') n.id,
    ];
    if (starts.isNotEmpty) return starts;

    final roots = [
      for (final id in nodes.keys)
        if ((inboundCount[id] ?? 0) == 0) id,
    ];
    if (roots.isNotEmpty) return roots;

    // Cycle / fully connected — fall back to config order.
    return nodes.keys.toList();
  }

  /// Kahn topological sort; appends leftover nodes in [orderHint] order.
  static List<String> _topologicalOrder({
    required Map<String, WorkflowExecutionNode> nodes,
    required Map<String, WorkflowExecutionEdge> edges,
    required Map<String, List<String>> outbound,
    required Map<String, int> inboundCount,
    required List<String> entryNodeIds,
    required List<String> orderHint,
  }) {
    final remainingIn = Map<String, int>.from(inboundCount);
    final queue = <String>[
      for (final id in entryNodeIds)
        if (nodes.containsKey(id)) id,
    ];
    // Ensure zero-inbound nodes not listed as entries still seed the queue.
    for (final id in orderHint) {
      if ((remainingIn[id] ?? 0) == 0 && !queue.contains(id)) {
        queue.add(id);
      }
    }

    final ordered = <String>[];
    final seen = <String>{};

    while (queue.isNotEmpty) {
      final id = queue.removeAt(0);
      if (!seen.add(id)) continue;
      ordered.add(id);

      for (final edgeId in outbound[id] ?? const <String>[]) {
        final edge = edges[edgeId];
        if (edge == null) continue;
        final next = edge.toNodeId;
        final nextIn = (remainingIn[next] ?? 0) - 1;
        remainingIn[next] = nextIn;
        if (nextIn <= 0 && !seen.contains(next)) {
          queue.add(next);
        }
      }
    }

    // Cycles / disconnected leftovers — preserve relative config order.
    for (final id in orderHint) {
      if (!seen.contains(id)) ordered.add(id);
    }
    return ordered;
  }
}
