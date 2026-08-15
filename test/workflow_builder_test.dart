import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_pos/models/configuration/configuration_sections.dart';
import 'package:restaurant_pos/runtime/runtime.dart';
import 'package:restaurant_pos/studio/component_registry.dart';
import 'package:restaurant_pos/studio/studio_section.dart';
import 'package:restaurant_pos/studio/workflow_canvas_controller.dart';
import 'package:restaurant_pos/studio/workflow_node_templates.dart';
import 'package:restaurant_pos/studio/workflow_palette_query.dart';

void main() {
  setUp(() {
    RuntimeBootstrap.resetForTesting();
  });

  group('StudioSection', () {
    test('workflowBuilder is active (not coming soon)', () {
      expect(StudioSection.workflowBuilder.isComingSoon, isFalse);
      expect(
        StudioSectionX.activeSections,
        contains(StudioSection.workflowBuilder),
      );
      expect(
        StudioSectionX.comingSoonSections,
        isNot(contains(StudioSection.workflowBuilder)),
      );
    });
  });

  group('WorkflowPaletteQuery', () {
    test('catalog lists registry workflow IDs', () {
      final catalog = WorkflowPaletteQuery.workflowCatalog();
      expect(catalog, isNotEmpty);
      expect(catalog.every((c) => c.category == 'workflow'), isTrue);
      for (final item in catalog) {
        expect(ComponentRegistry.find(item.id), isNotNull);
      }
      expect(catalog.map((c) => c.id), contains('workflow.start'));
      expect(catalog.map((c) => c.id), contains('workflow.notify'));
    });

    test('searchableGroups groups by Flow / Actions', () {
      final groups = WorkflowPaletteQuery.searchableGroups();
      expect(groups.keys, containsAll(['Flow', 'Actions']));
      expect(
        groups['Flow']!.map((c) => c.id),
        containsAll(['workflow.start', 'workflow.end', 'workflow.condition']),
      );
      expect(
        groups['Actions']!.map((c) => c.id),
        containsAll(['workflow.action', 'workflow.notify']),
      );
    });

    test('search filters by label and id', () {
      final groups = WorkflowPaletteQuery.searchableGroups(query: 'notify');
      final ids = groups.values.expand((e) => e).map((c) => c.id).toList();
      expect(ids, ['workflow.notify']);
    });
  });

  group('WorkflowNodeTemplates', () {
    test('start/end are unique; actions allow duplicates', () {
      expect(WorkflowNodeTemplates.allowsDuplicates('workflow.start'), isFalse);
      expect(WorkflowNodeTemplates.allowsDuplicates('workflow.end'), isFalse);
      expect(WorkflowNodeTemplates.allowsDuplicates('workflow.notify'), isTrue);
      expect(WorkflowNodeTemplates.allowsDuplicates('workflow.action'), isTrue);
    });

    test('default props seed notify / delay / condition', () {
      expect(
        WorkflowNodeTemplates.defaultProps('workflow.notify')['message'],
        'Notification',
      );
      expect(
        WorkflowNodeTemplates.defaultProps('workflow.delay')['seconds'],
        '5',
      );
      expect(
        WorkflowNodeTemplates.defaultProps('workflow.condition')
            .containsKey('expression'),
        isTrue,
      );
    });

    test('validateNode flags required props and invalid delay', () {
      expect(
        WorkflowNodeTemplates.validateNode(
          componentId: 'workflow.notify',
          enabled: true,
          x: 0,
          y: 0,
          props: const {},
        ),
        contains('Message is required'),
      );
      expect(
        WorkflowNodeTemplates.validateNode(
          componentId: 'workflow.delay',
          enabled: true,
          x: 0,
          y: 0,
          props: const {'seconds': '0'},
        ),
        contains('Seconds must be greater than zero'),
      );
      expect(
        WorkflowNodeTemplates.validateNode(
          componentId: 'workflow.notify',
          enabled: false,
          x: 0,
          y: 0,
          props: const {},
        ),
        isEmpty,
      );
    });
  });

  group('WorkflowCanvasController', () {
    test('add / connect / select mutate Studio draft until Save', () {
      final controller = WorkflowCanvasController(
        WorkflowConfiguration.defaults(),
      );
      expect(controller.isDirty, isFalse);

      final startId = controller.addNode('workflow.start');
      final notifyId = controller.addNode('workflow.notify');
      expect(startId, isNotNull);
      expect(notifyId, isNotNull);
      expect(controller.isDirty, isTrue);
      expect(controller.nodes, hasLength(2));
      expect(controller.nodes[1].props['message'], 'Notification');

      controller.selectNode(startId);
      controller.beginConnect();
      expect(controller.isConnecting, isTrue);
      expect(controller.completeConnect(notifyId!), isTrue);
      expect(controller.edges, hasLength(1));
      expect(controller.edges.first.fromNodeId, startId);
      expect(controller.edges.first.toNodeId, notifyId);
      expect(controller.selectionKind, WorkflowCanvasSelection.edge);

      controller.setEdgeLabel('ok');
      expect(controller.selectedEdge!.label, 'ok');

      expect(controller.draft.nodes, isNotEmpty);
      controller.reset(WorkflowConfiguration.defaults());
      expect(controller.isDirty, isFalse);
      expect(controller.nodes, isEmpty);
      controller.dispose();
    });

    test('unique duplicate rules block second start/end', () {
      final controller = WorkflowCanvasController(
        WorkflowConfiguration.defaults(),
      );
      expect(controller.addNode('workflow.start'), isNotNull);
      expect(controller.canAdd('workflow.start'), isFalse);
      expect(controller.addNode('workflow.start'), isNull);
      expect(controller.countOf('workflow.start'), 1);

      expect(controller.addNode('workflow.end'), isNotNull);
      expect(controller.addNode('workflow.end'), isNull);
      expect(
        controller.placedUniqueIds,
        containsAll(['workflow.start', 'workflow.end']),
      );

      expect(controller.addNode('workflow.notify'), isNotNull);
      expect(controller.addNode('workflow.notify'), isNotNull);
      expect(controller.countOf('workflow.notify'), 2);
      controller.dispose();
    });

    test('removeByComponentId clears unique placement', () {
      final controller = WorkflowCanvasController(
        WorkflowConfiguration.defaults(),
      );
      controller.addNode('workflow.start');
      expect(controller.removeByComponentId('workflow.start'), isTrue);
      expect(controller.canAdd('workflow.start'), isTrue);
      controller.dispose();
    });

    test('addNode at drop coordinates with template props', () {
      final controller = WorkflowCanvasController(
        WorkflowConfiguration.defaults(),
      );
      final id = controller.addNode('workflow.action', x: 120, y: 80);
      expect(id, isNotNull);
      expect(controller.nodes.single.x, 120);
      expect(controller.nodes.single.y, 80);
      expect(controller.nodes.single.props['kind'], 'action');
      controller.dispose();
    });

    test('remove node drops incident edges', () {
      final controller = WorkflowCanvasController(
        const WorkflowConfiguration(
          nodes: [
            WorkflowNode(id: 'a', componentId: 'workflow.start'),
            WorkflowNode(id: 'b', componentId: 'workflow.end'),
          ],
          edges: [
            WorkflowEdge(id: 'e1', fromNodeId: 'a', toNodeId: 'b'),
          ],
        ),
      );
      controller.selectNode('a');
      controller.removeSelected();
      expect(controller.nodes.map((n) => n.id), ['b']);
      expect(controller.edges, isEmpty);
      controller.dispose();
    });

    test('reject non-workflow component ids', () {
      final controller = WorkflowCanvasController(
        WorkflowConfiguration.defaults(),
      );
      expect(controller.addNode('dashboard.revenue'), isNull);
      expect(controller.canAdd('dashboard.revenue'), isFalse);
      expect(controller.nodes, isEmpty);
      controller.dispose();
    });

    test('live resolve preview matches draft graph', () {
      final controller = WorkflowCanvasController(
        WorkflowConfiguration.defaults(),
      );
      final a = controller.addNode('workflow.start')!;
      final b = controller.addNode('workflow.notify')!;
      controller.beginConnect(a);
      controller.completeConnect(b);

      final graph = RuntimeBootstrap.ensureInitialized()
          .workflow
          .resolve(controller.draft);
      expect(graph.orderedNodeIds, [a, b]);
      expect(graph.entryNodeIds, [a]);
      expect(graph.edges, hasLength(1));
      controller.dispose();
    });

    test('display name / position / reset template update draft', () {
      final controller = WorkflowCanvasController(
        WorkflowConfiguration.defaults(),
      );
      final id = controller.addNode('workflow.notify')!;
      controller.selectNode(id);
      expect(controller.selectionIsValid, isTrue);

      controller.setDisplayName('Kitchen alert');
      controller.setNodeProp('message', 'Ready');
      controller.setSelectedPosition(x: 200, y: 140);
      expect(
        WorkflowNodeTemplates.displayNameOf(controller.selectedNode!.props),
        'Kitchen alert',
      );
      expect(controller.selectedNode!.props['message'], 'Ready');
      expect(controller.selectedNode!.x, 200);
      expect(controller.selectedNode!.y, 140);

      controller.setNodeProp('message', '');
      expect(controller.selectionValidationIssues, contains('Message is required'));

      controller.resetSelectedToTemplate();
      expect(controller.selectedNode!.props['message'], 'Notification');
      expect(
        WorkflowNodeTemplates.displayNameOf(controller.selectedNode!.props),
        'Kitchen alert',
      );
      expect(controller.selectionIsValid, isTrue);
      controller.dispose();
    });

    test('edge label and validation for dangling endpoints', () {
      final controller = WorkflowCanvasController(
        const WorkflowConfiguration(
          nodes: [
            WorkflowNode(id: 'a', componentId: 'workflow.start'),
          ],
          edges: [
            WorkflowEdge(id: 'e1', fromNodeId: 'a', toNodeId: 'missing'),
          ],
        ),
      );
      controller.selectEdge('e1');
      expect(controller.selectionValidationIssues, contains('To node is missing'));
      controller.setEdgeLabel('yes');
      expect(controller.selectedEdge!.label, 'yes');
      controller.dispose();
    });
  });
}
