import '../runtime/component_id_resolver.dart';

/// Input kind for a template prop field in the Workflow Builder inspector.
enum WorkflowPropFieldKind {
  text,
  number,
}

/// One editable prop declared by a [WorkflowNodeTemplate].
class WorkflowPropField {
  const WorkflowPropField({
    required this.key,
    required this.label,
    this.hint,
    this.kind = WorkflowPropFieldKind.text,
    this.requiredWhenEnabled = false,
  });

  final String key;
  final String label;
  final String? hint;
  final WorkflowPropFieldKind kind;

  /// When true, an empty value on an enabled node is a validation error.
  final bool requiredWhenEnabled;
}

/// Default props + duplicate policy for a workflow registry component.
///
/// Used by the Workflow Builder palette / canvas / inspector only — not
/// persisted as its own configuration section.
class WorkflowNodeTemplate {
  const WorkflowNodeTemplate({
    required this.componentId,
    this.defaultProps = const {},
    this.fields = const [],
    this.allowsDuplicates = true,
  });

  /// Canonical Component Registry ID (`workflow.notify`, …).
  final String componentId;

  /// Seeded into [WorkflowNode.props] when the node is first added.
  final Map<String, dynamic> defaultProps;

  /// Inspector fields (template props). Does not include Studio displayName.
  final List<WorkflowPropField> fields;

  /// When false, at most one instance of [componentId] may exist on the canvas
  /// (e.g. a single `workflow.start` / `workflow.end`).
  final bool allowsDuplicates;
}

/// Registry-driven node templates for the Workflow Builder.
abstract final class WorkflowNodeTemplates {
  /// Studio-only display label stored in [WorkflowNode.props].
  static const displayNameKey = 'displayName';

  static const _templates = <String, WorkflowNodeTemplate>{
    'workflow.start': WorkflowNodeTemplate(
      componentId: 'workflow.start',
      allowsDuplicates: false,
    ),
    'workflow.end': WorkflowNodeTemplate(
      componentId: 'workflow.end',
      allowsDuplicates: false,
    ),
    'workflow.action': WorkflowNodeTemplate(
      componentId: 'workflow.action',
      defaultProps: {'kind': 'action'},
      fields: [
        WorkflowPropField(
          key: 'kind',
          label: 'Kind',
          hint: 'Action kind / handler key',
          requiredWhenEnabled: true,
        ),
      ],
    ),
    'workflow.condition': WorkflowNodeTemplate(
      componentId: 'workflow.condition',
      defaultProps: {'expression': ''},
      fields: [
        WorkflowPropField(
          key: 'expression',
          label: 'Expression',
          hint: 'Condition expression',
          requiredWhenEnabled: true,
        ),
      ],
    ),
    'workflow.notify': WorkflowNodeTemplate(
      componentId: 'workflow.notify',
      defaultProps: {'message': 'Notification'},
      fields: [
        WorkflowPropField(
          key: 'message',
          label: 'Message',
          hint: 'Notification text',
          requiredWhenEnabled: true,
        ),
      ],
    ),
    'workflow.delay': WorkflowNodeTemplate(
      componentId: 'workflow.delay',
      defaultProps: {'seconds': '5'},
      fields: [
        WorkflowPropField(
          key: 'seconds',
          label: 'Seconds',
          hint: 'Positive delay in seconds',
          kind: WorkflowPropFieldKind.number,
          requiredWhenEnabled: true,
        ),
      ],
    ),
  };

  /// Template for [componentId], or a permissive fallback for unknown IDs.
  static WorkflowNodeTemplate forComponentId(String componentId) {
    final canonical = ComponentIdResolver.canonicalize(componentId.trim());
    return _templates[canonical] ??
        WorkflowNodeTemplate(
          componentId: canonical,
          allowsDuplicates: true,
        );
  }

  static bool allowsDuplicates(String componentId) =>
      forComponentId(componentId).allowsDuplicates;

  static Map<String, dynamic> defaultProps(String componentId) =>
      Map<String, dynamic>.from(forComponentId(componentId).defaultProps);

  static List<WorkflowPropField> fields(String componentId) =>
      List<WorkflowPropField>.from(forComponentId(componentId).fields);

  /// Studio display name from node props, or null when unset.
  static String? displayNameOf(Map<String, dynamic> props) {
    final raw = props[displayNameKey]?.toString().trim();
    if (raw == null || raw.isEmpty) return null;
    return raw;
  }

  /// Draft-only validation messages for a node (empty = valid).
  static List<String> validateNode({
    required String componentId,
    required bool enabled,
    required double x,
    required double y,
    required Map<String, dynamic> props,
  }) {
    final issues = <String>[];
    if (x < 0 || y < 0) {
      issues.add('Position must be non-negative');
    }
    if (!enabled) return issues;

    final template = forComponentId(componentId);
    for (final field in template.fields) {
      final raw = props[field.key]?.toString().trim() ?? '';
      if (field.requiredWhenEnabled && raw.isEmpty) {
        issues.add('${field.label} is required');
        continue;
      }
      if (field.kind == WorkflowPropFieldKind.number && raw.isNotEmpty) {
        final value = num.tryParse(raw);
        if (value == null) {
          issues.add('${field.label} must be a number');
        } else if (value <= 0) {
          issues.add('${field.label} must be greater than zero');
        }
      }
    }
    return issues;
  }

  /// Draft-only validation for an edge against known node ids.
  static List<String> validateEdge({
    required String fromNodeId,
    required String toNodeId,
    required Set<String> nodeIds,
  }) {
    final issues = <String>[];
    if (fromNodeId.isEmpty || !nodeIds.contains(fromNodeId)) {
      issues.add('From node is missing');
    }
    if (toNodeId.isEmpty || !nodeIds.contains(toNodeId)) {
      issues.add('To node is missing');
    }
    if (fromNodeId.isNotEmpty && fromNodeId == toNodeId) {
      issues.add('Edge cannot connect a node to itself');
    }
    return issues;
  }
}
