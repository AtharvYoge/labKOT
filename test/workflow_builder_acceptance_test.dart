import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/configuration/configuration_sections.dart';
import 'package:restaurant_pos/models/configuration/configuration_snapshot.dart';
import 'package:restaurant_pos/runtime/runtime.dart';
import 'package:restaurant_pos/services/configuration/configuration_service.dart';
import 'package:restaurant_pos/services/database/configuration_repository.dart';
import 'package:restaurant_pos/services/order_service.dart';
import 'package:restaurant_pos/studio/component_registry.dart';
import 'package:restaurant_pos/studio/workflow_canvas_controller.dart';
import 'package:restaurant_pos/studio/workflow_node_templates.dart';
import 'package:restaurant_pos/studio/workflow_palette_query.dart';

import 'support/test_database.dart';

void main() {
  setUpAll(configureTestDatabase);

  setUp(() async {
    await resetTestDatabase();
    RuntimeBootstrap.resetForTesting();
  });

  Future<void> bootOwnerConfig() async {
    final service =
        OrderService.local(enablePolling: false, resetOnStart: true);
    await service.initialized;
    service.dispose();
    await ConfigurationService.instance.initialize(isOwner: true);
  }

  group('Step 6C.7 acceptance — save / load / runtime / migration / validation',
      () {
    test('palette catalog is registry workflow subset with Flow/Actions groups',
        () {
      final catalog = WorkflowPaletteQuery.workflowCatalog();
      expect(catalog, isNotEmpty);
      for (final item in catalog) {
        expect(ComponentRegistry.find(item.id), isNotNull);
        expect(item.category, 'workflow');
      }
      final groups = WorkflowPaletteQuery.searchableGroups();
      expect(groups.keys, containsAll(['Flow', 'Actions']));
    });

    test('known short aliases agree between migration and ComponentIdResolver',
        () {
      const pairs = <String, String>{
        'start': 'workflow.start',
        'trigger': 'workflow.start',
        'end': 'workflow.end',
        'finish': 'workflow.end',
        'action': 'workflow.action',
        'condition': 'workflow.condition',
        'branch': 'workflow.condition',
        'notify': 'workflow.notify',
        'notification': 'workflow.notify',
        'delay': 'workflow.delay',
        'wait': 'workflow.delay',
      };
      for (final entry in pairs.entries) {
        expect(ComponentIdResolver.canonicalize(entry.key), entry.value);
        final migrated = WorkflowConfiguration.fromJson({
          'steps': [
            {'id': 'n', 'type': entry.key},
          ],
        });
        expect(migrated.nodes.single.componentId, entry.value);
      }
    });

    test('controller remount-style draft keeps dirty against baseline', () {
      final baseline = WorkflowConfiguration.defaults();
      final dirty = const WorkflowConfiguration(
        nodes: [
          WorkflowNode(id: 'a', componentId: 'workflow.start'),
          WorkflowNode(
            id: 'b',
            componentId: 'workflow.notify',
            props: {'message': 'Hi'},
          ),
        ],
        edges: [
          WorkflowEdge(id: 'e1', fromNodeId: 'a', toNodeId: 'b'),
        ],
      );
      final controller = WorkflowCanvasController(baseline, draft: dirty);
      expect(controller.isDirty, isTrue);
      expect(controller.source, baseline);
      expect(controller.draft, dirty);
      controller.reset(baseline);
      expect(controller.isDirty, isFalse);
      expect(controller.nodes, isEmpty);
      controller.dispose();
    });

    test('validation blocks empty notify message when enabled', () {
      final controller = WorkflowCanvasController(
        WorkflowConfiguration.defaults(),
      );
      final id = controller.addNode('workflow.notify')!;
      controller.selectNode(id);
      expect(controller.selectionIsValid, isTrue);
      controller.setNodeProp('message', '');
      expect(
        controller.selectionValidationIssues,
        contains('Message is required'),
      );
      controller.setNodeEnabled(false);
      expect(controller.selectionIsValid, isTrue);
      controller.dispose();
    });

    test('updateWorkflow → repository reload → Runtime resolve', () async {
      await bootOwnerConfig();
      final service = ConfigurationService.instance;
      final before = service.configurationVersion;
      final next = const WorkflowConfiguration(
        nodes: [
          WorkflowNode(id: 'start', componentId: 'workflow.start'),
          WorkflowNode(
            id: 'notify',
            componentId: 'workflow.notify',
            props: {'message': 'Saved'},
          ),
          WorkflowNode(id: 'end', componentId: 'workflow.end'),
        ],
        edges: [
          WorkflowEdge(id: 'e1', fromNodeId: 'start', toNodeId: 'notify'),
          WorkflowEdge(id: 'e2', fromNodeId: 'notify', toNodeId: 'end'),
        ],
      );

      final saved = await service.updateWorkflow(next);
      expect(saved.configurationVersion, before + 1);
      expect(saved.workflow, next);

      final reloaded = await ConfigurationRepository().loadSnapshot();
      expect(reloaded.configurationVersion, saved.configurationVersion);
      expect(reloaded.workflow, next);

      final engine = RuntimeBootstrap.ensureInitialized();
      final graph = engine.workflow.resolve(reloaded.workflow);
      expect(graph.orderedNodeIds, ['start', 'notify', 'end']);
      expect(graph.entryNodeIds, ['start']);
      expect(graph.edges, hasLength(2));
      expect(graph.nodes['notify']!.props['message'], 'Saved');
      expect(engine.workflow.parse(reloaded.workflow).first.componentId,
          'workflow.start');
    });

    test('commitSnapshot persists workflow and bumps version', () async {
      await bootOwnerConfig();
      final service = ConfigurationService.instance;
      final before = service.configurationVersion;
      final engine = RuntimeBootstrap.ensureInitialized();

      final workflow = const WorkflowConfiguration(
        nodes: [
          WorkflowNode(id: 's', componentId: 'workflow.start'),
          WorkflowNode(id: 'a', componentId: 'workflow.action'),
        ],
        edges: [
          WorkflowEdge(id: 'e', fromNodeId: 's', toNodeId: 'a'),
        ],
      );
      final draft = service.snapshot.copyWith(workflow: workflow);
      final saved = await service.commitSnapshot(draft);

      expect(saved.configurationVersion, before + 1);
      expect(saved.workflow.nodes.map((n) => n.componentId).toList(), [
        'workflow.start',
        'workflow.action',
      ]);

      final graph = engine.workflow.resolve(saved.workflow);
      expect(graph.orderedNodeIds, ['s', 'a']);
      expect(service.workflow, saved.workflow);

      final reloaded = await ConfigurationRepository().loadSnapshot();
      expect(reloaded.workflow, saved.workflow);
    });

    test('legacy definitionJson migrates → save → reload → resolve', () async {
      await bootOwnerConfig();
      final service = ConfigurationService.instance;
      final migrated = WorkflowConfiguration.fromJson({
        'definitionJson':
            '{"steps":[{"id":"s1","type":"notify","message":"hi"},'
            '{"id":"s2","type":"end"}]}',
      });
      expect(migrated.nodes.map((n) => n.componentId).toList(), [
        'workflow.notify',
        'workflow.end',
      ]);
      expect(migrated.edges, hasLength(1));

      final saved = await service.updateWorkflow(migrated);
      expect(saved.workflow.toJson().containsKey('definitionJson'), isFalse);
      expect(saved.workflow.toJson().containsKey('nodes'), isTrue);

      final reloaded = await ConfigurationRepository().loadSnapshot();
      expect(reloaded.workflow, saved.workflow);

      final graph =
          RuntimeBootstrap.ensureInitialized().workflow.resolve(reloaded.workflow);
      expect(graph.orderedNodeIds, ['s1', 's2']);
      expect(graph.nodes['s1']!.props['message'], 'hi');
    });

    test('top-level steps migrate → resolve; corrupt definitionJson is empty',
        () {
      final fromSteps = WorkflowConfiguration.fromJson({
        'steps': [
          {'id': 'a', 'type': 'trigger'},
          {'id': 'b', 'type': 'wait', 'seconds': '3'},
          {'id': 'c', 'type': 'finish'},
        ],
      });
      expect(fromSteps.nodes.map((n) => n.componentId).toList(), [
        'workflow.start',
        'workflow.delay',
        'workflow.end',
      ]);
      final graph =
          RuntimeBootstrap.ensureInitialized().workflow.resolve(fromSteps);
      expect(graph.orderedNodeIds, ['a', 'b', 'c']);
      expect(graph.nodes['b']!.props['seconds'], '3');

      final corrupt = WorkflowConfiguration.fromJson({
        'definitionJson': '{not-json',
      });
      expect(corrupt.nodes, isEmpty);
      expect(corrupt.edges, isEmpty);
      expect(
        RuntimeBootstrap.engine.workflow.resolve(corrupt).isEmpty,
        isTrue,
      );
    });

    test('unknown legacy type becomes workflow.action with kind and resolves',
        () {
      final migrated = WorkflowConfiguration.fromJson({
        'steps': [
          {'id': 'x', 'type': 'customHandler', 'payload': 1},
        ],
      });
      expect(migrated.nodes.single.componentId, 'workflow.action');
      expect(migrated.nodes.single.props['kind'], 'customHandler');
      expect(migrated.nodes.single.props['payload'], 1);
      expect(ComponentRegistry.find('workflow.action'), isNotNull);

      final graph =
          RuntimeBootstrap.ensureInitialized().workflow.resolve(migrated);
      expect(graph.orderedNodeIds, ['x']);
      expect(graph.nodes['x']!.componentId, 'workflow.action');
      expect(graph.nodes['x']!.props['kind'], 'customHandler');
    });

    test('execute remains a no-op after resolve', () async {
      final engine = RuntimeBootstrap.ensureInitialized();
      final config = WorkflowConfiguration.fromJson({
        'nodes': [
          {
            'id': 'n1',
            'componentId': 'workflow.notify',
            'props': {'message': 'x'},
          },
        ],
        'edges': [],
      });
      await engine.workflow.execute(
        RenderContext(
          snapshot: ConfigurationSnapshot.defaults(),
          screenSize: const Size(800, 600),
          platform: TargetPlatform.macOS,
        ),
        config,
      );
      expect(engine.workflow.resolve(config).orderedNodes, hasLength(1));
    });

    test('template reset preserves displayName and restores defaults', () {
      final controller = WorkflowCanvasController(
        WorkflowConfiguration.defaults(),
      );
      final id = controller.addNode('workflow.delay')!;
      controller.selectNode(id);
      controller.setDisplayName('Wait gate');
      controller.setNodeProp('seconds', '0');
      expect(
        controller.selectionValidationIssues,
        contains('Seconds must be greater than zero'),
      );
      controller.resetSelectedToTemplate();
      expect(controller.selectedNode!.props['seconds'], '5');
      expect(
        WorkflowNodeTemplates.displayNameOf(controller.selectedNode!.props),
        'Wait gate',
      );
      expect(controller.selectionIsValid, isTrue);
      controller.dispose();
    });
  });
}
