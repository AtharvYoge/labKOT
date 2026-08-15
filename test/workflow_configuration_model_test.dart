import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/configuration/configuration_sections.dart';
import 'package:restaurant_pos/models/configuration/configuration_snapshot.dart';
import 'package:restaurant_pos/runtime/runtime.dart';
import 'package:restaurant_pos/studio/component_registry.dart';

void main() {
  setUp(() {
    RuntimeBootstrap.resetForTesting();
  });

  group('WorkflowNode / WorkflowEdge', () {
    test('json round-trip and value equality', () {
      const node = WorkflowNode(
        id: 'n1',
        componentId: 'workflow.notify',
        x: 40,
        y: 80,
        enabled: true,
        props: {'message': 'hi'},
      );
      const edge = WorkflowEdge(
        id: 'e1',
        fromNodeId: 'n1',
        toNodeId: 'n2',
        label: 'ok',
      );
      expect(WorkflowNode.fromJson(node.toJson()), node);
      expect(WorkflowEdge.fromJson(edge.toJson()), edge);
      expect(node.copyWith(enabled: false).enabled, isFalse);
      expect(edge.copyWith(clearLabel: true).label, isNull);
    });
  });

  group('WorkflowConfiguration', () {
    test('defaults are an empty typed graph', () {
      final defaults = WorkflowConfiguration.defaults();
      expect(defaults.version, 1);
      expect(defaults.nodes, isEmpty);
      expect(defaults.edges, isEmpty);
      expect(defaults.metadata, isEmpty);
      expect(defaults.toJson().containsKey('nodes'), isTrue);
      expect(defaults.toJson().containsKey('edges'), isTrue);
      expect(defaults.toJson().containsKey('definitionJson'), isFalse);
    });

    test('toJson / fromJson round-trip typed graph', () {
      final original = WorkflowConfiguration(
        version: 1,
        nodes: const [
          WorkflowNode(id: 'start', componentId: 'workflow.start', x: 0, y: 0),
          WorkflowNode(
            id: 'notify',
            componentId: 'workflow.notify',
            x: 0,
            y: 120,
            props: {'message': 'Ready'},
          ),
          WorkflowNode(id: 'end', componentId: 'workflow.end', x: 0, y: 240),
        ],
        edges: const [
          WorkflowEdge(id: 'e1', fromNodeId: 'start', toNodeId: 'notify'),
          WorkflowEdge(id: 'e2', fromNodeId: 'notify', toNodeId: 'end'),
        ],
        metadata: const {'source': 'test'},
      );
      final restored = WorkflowConfiguration.fromJson(original.toJson());
      expect(restored, original);
      for (final node in restored.nodes) {
        expect(ComponentRegistry.find(node.componentId), isNotNull);
      }
    });

    test('kitchenStations catalog round-trips in workflow metadata', () {
      final withStations = WorkflowConfiguration.defaults()
          .upsertKitchenStation(
            const KitchenStation(id: 'grill', label: 'Grill'),
          )
          .upsertKitchenStation(
            const KitchenStation(id: 'bar', label: 'Bar Station'),
          );
      expect(withStations.kitchenStations, hasLength(2));
      expect(withStations.kitchenStationById('grill')!.label, 'Grill');
      expect(withStations.stationDisplayLabel('bar'), 'Bar Station');
      expect(withStations.stationDisplayLabel('unknown'), 'unknown');

      final restored = WorkflowConfiguration.fromJson(withStations.toJson());
      expect(restored.kitchenStations, withStations.kitchenStations);
      expect(
        restored.metadata[WorkflowConfiguration.kitchenStationsMetadataKey],
        isA<List>(),
      );

      final removed = restored.removeKitchenStation('grill');
      expect(removed.kitchenStationById('grill'), isNull);
      expect(removed.kitchenStations, hasLength(1));
    });

    test('migrates legacy definitionJson steps to nodes + edges', () {
      final migrated = WorkflowConfiguration.fromJson({
        'definitionJson':
            '{"steps":[{"id":"s1","type":"notify","message":"hi"},'
            '{"id":"s2","type":"end"}]}',
      });
      expect(migrated.nodes.map((n) => n.id).toList(), ['s1', 's2']);
      expect(migrated.nodes[0].componentId, 'workflow.notify');
      expect(migrated.nodes[0].props['message'], 'hi');
      expect(migrated.nodes[1].componentId, 'workflow.end');
      expect(migrated.edges, hasLength(1));
      expect(migrated.edges.first.fromNodeId, 's1');
      expect(migrated.edges.first.toNodeId, 's2');
    });

    test('migrates top-level legacy steps array', () {
      final migrated = WorkflowConfiguration.fromJson({
        'steps': [
          {'id': 'a', 'type': 'start'},
          {'id': 'b', 'type': 'action', 'name': 'print'},
        ],
      });
      expect(migrated.nodes.map((n) => n.componentId).toList(), [
        'workflow.start',
        'workflow.action',
      ]);
      expect(migrated.nodes[1].props['name'], 'print');
      expect(migrated.edges, hasLength(1));
    });

    test('unknown legacy types become workflow.action with kind', () {
      final migrated = WorkflowConfiguration.fromJson({
        'steps': [
          {'id': 'x', 'type': 'customHandler', 'payload': 1},
        ],
      });
      expect(migrated.nodes.single.componentId, 'workflow.action');
      expect(migrated.nodes.single.props['kind'], 'customHandler');
      expect(migrated.nodes.single.props['payload'], 1);
    });

    test('empty / missing workflow section falls back to defaults', () {
      expect(
        WorkflowConfiguration.fromJson({}),
        WorkflowConfiguration.defaults(),
      );
      final snapshot = ConfigurationSnapshot.fromJson({
        'configurationVersion': 1,
      });
      expect(snapshot.workflow, WorkflowConfiguration.defaults());
    });

    test('ComponentIdResolver aliases match workflow short types', () {
      expect(ComponentIdResolver.canonicalize('notify'), 'workflow.notify');
      expect(ComponentIdResolver.canonicalize('start'), 'workflow.start');
      expect(
        ComponentIdResolver.canonicalize('condition'),
        'workflow.condition',
      );
    });
  });

  group('PassthroughWorkflowRuntime', () {
    test('resolve builds execution graph from nodes/edges', () {
      final engine = RuntimeBootstrap.ensureInitialized();
      const config = WorkflowConfiguration(
        nodes: [
          WorkflowNode(id: 'start', componentId: 'workflow.start'),
          WorkflowNode(
            id: 'notify',
            componentId: 'workflow.notify',
            props: {'message': 'hi'},
          ),
          WorkflowNode(id: 'end', componentId: 'workflow.end'),
          WorkflowNode(
            id: 'disabled',
            componentId: 'workflow.delay',
            enabled: false,
          ),
        ],
        edges: [
          WorkflowEdge(id: 'e1', fromNodeId: 'start', toNodeId: 'notify'),
          WorkflowEdge(id: 'e2', fromNodeId: 'notify', toNodeId: 'end'),
          WorkflowEdge(id: 'e3', fromNodeId: 'notify', toNodeId: 'disabled'),
        ],
      );

      final graph = engine.workflow.resolve(config);
      expect(graph.nodes.keys.toSet(), {'start', 'notify', 'end'});
      expect(graph.edges.keys.toSet(), {'e1', 'e2'});
      expect(graph.entryNodeIds, ['start']);
      expect(graph.orderedNodeIds, ['start', 'notify', 'end']);
      expect(graph.nodes['notify']!.outboundEdgeIds, ['e2']);
      expect(graph.nodes['notify']!.props['message'], 'hi');
    });

    test('parse projects topological order with registry componentIds', () {
      final engine = RuntimeBootstrap.ensureInitialized();
      const config = WorkflowConfiguration(
        nodes: [
          WorkflowNode(id: 'b', componentId: 'workflow.end'),
          WorkflowNode(id: 'a', componentId: 'workflow.start'),
        ],
        edges: [
          WorkflowEdge(id: 'e', fromNodeId: 'a', toNodeId: 'b'),
        ],
      );
      final steps = engine.workflow.parse(config);
      expect(steps.map((s) => s.id).toList(), ['a', 'b']);
      expect(steps.first.componentId, 'workflow.start');
      expect(ComponentRegistry.find(steps.first.componentId), isNotNull);
    });

    test('skips unknown registry component ids', () {
      final engine = RuntimeBootstrap.ensureInitialized();
      const config = WorkflowConfiguration(
        nodes: [
          WorkflowNode(id: 'ok', componentId: 'workflow.action'),
          WorkflowNode(id: 'bad', componentId: 'workflow.unknownThing'),
        ],
        edges: [],
      );
      final graph = engine.workflow.resolve(config);
      expect(graph.nodes.keys, ['ok']);
    });

    test('execute resolves graph but remains a no-op', () async {
      final engine = RuntimeBootstrap.ensureInitialized();
      final config = WorkflowConfiguration.fromJson({
        'nodes': [
          {
            'id': 's1',
            'componentId': 'workflow.notify',
            'props': {'message': 'hi'},
          },
        ],
        'edges': [],
      });
      await engine.workflow.execute(
        RenderContext(
          snapshot: ConfigurationSnapshot.defaults(),
          screenSize: const Size(1280, 800),
          platform: TargetPlatform.macOS,
        ),
        config,
      );
      expect(engine.workflow.resolve(config).orderedNodes, hasLength(1));
    });
  });
}
