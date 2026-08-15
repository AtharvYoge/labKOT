import 'package:flutter/material.dart';

import '../../models/configuration/configuration_sections.dart';
import '../../studio/component_registry.dart';
import '../../studio/workflow_canvas_controller.dart';
import '../../studio/workflow_node_templates.dart';

/// Node canvas with edge connections for the Workflow Builder.
///
/// Accepts palette drag-drops (`DragTarget<String>` of registry component IDs).
class WorkflowBuilderCanvas extends StatelessWidget {
  const WorkflowBuilderCanvas({super.key, required this.controller});

  final WorkflowCanvasController controller;

  static const nodeWidth = 168.0;
  static const nodeHeight = 72.0;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final nodes = controller.nodes;
        final edges = controller.edges;

        return DragTarget<String>(
          onWillAcceptWithDetails: (details) =>
              controller.canAdd(details.data),
          onAcceptWithDetails: (details) {
            if (!controller.canAdd(details.data)) return;
            final box = context.findRenderObject() as RenderBox?;
            if (box == null) {
              controller.addNode(details.data);
              return;
            }
            final local = box.globalToLocal(details.offset);
            controller.addNode(
              details.data,
              x: (local.dx - nodeWidth / 2).clamp(0, 4000),
              y: (local.dy - nodeHeight / 2).clamp(0, 4000),
            );
          },
          builder: (context, candidate, _) {
            final accepting = candidate.isNotEmpty;
            return DecoratedBox(
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: accepting
                      ? colorScheme.primary
                      : colorScheme.outlineVariant,
                  width: accepting ? 2 : 1,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: nodes.isEmpty
                    ? Center(
                        child: Text(
                          accepting
                              ? 'Drop to add action'
                              : 'Drag or tap-add actions from the palette',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: accepting
                                        ? colorScheme.primary
                                        : colorScheme.onSurfaceVariant,
                                  ),
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          final width =
                              constraints.maxWidth.clamp(480.0, 4000.0);
                          final height =
                              constraints.maxHeight.clamp(360.0, 4000.0);
                          return SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: SingleChildScrollView(
                              child: SizedBox(
                                width: width,
                                height: height,
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Positioned.fill(
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTapUp: (details) {
                                          final edgeId = _hitEdge(
                                            details.localPosition,
                                            nodes,
                                            edges,
                                          );
                                          if (edgeId != null) {
                                            controller.selectEdge(edgeId);
                                          } else {
                                            controller.clearSelection();
                                          }
                                        },
                                        child: CustomPaint(
                                          painter: _EdgePainter(
                                            nodes: nodes,
                                            edges: edges,
                                            selectedEdgeId:
                                                controller.selectedEdgeId,
                                            colorScheme: colorScheme,
                                          ),
                                        ),
                                      ),
                                    ),
                                    for (final node in nodes)
                                      Positioned(
                                        left: node.x,
                                        top: node.y,
                                        child: _NodeCard(
                                          node: node,
                                          selected:
                                              controller.selectedNodeId ==
                                                  node.id,
                                          connectSource:
                                              controller.connectFromNodeId ==
                                                  node.id,
                                          onTap: () => controller
                                              .onNodeTapped(node.id),
                                          onDrag: (dx, dy) {
                                            controller.moveNode(
                                              node.id,
                                              node.x + dx,
                                              node.y + dy,
                                            );
                                          },
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            );
          },
        );
      },
    );
  }
}

String? _hitEdge(
  Offset position,
  List<WorkflowNode> nodes,
  List<WorkflowEdge> edges,
) {
  final byId = {for (final n in nodes) n.id: n};
  for (final edge in edges.reversed) {
    final from = byId[edge.fromNodeId];
    final to = byId[edge.toNodeId];
    if (from == null || to == null) continue;
    final a = Offset(
      from.x + WorkflowBuilderCanvas.nodeWidth / 2,
      from.y + WorkflowBuilderCanvas.nodeHeight / 2,
    );
    final b = Offset(
      to.x + WorkflowBuilderCanvas.nodeWidth / 2,
      to.y + WorkflowBuilderCanvas.nodeHeight / 2,
    );
    if (_distanceToSegment(position, a, b) <= 8) return edge.id;
  }
  return null;
}

double _distanceToSegment(Offset p, Offset a, Offset b) {
  final ab = b - a;
  final len2 = ab.dx * ab.dx + ab.dy * ab.dy;
  if (len2 == 0) return (p - a).distance;
  var t = ((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / len2;
  t = t.clamp(0.0, 1.0);
  final proj = Offset(a.dx + ab.dx * t, a.dy + ab.dy * t);
  return (p - proj).distance;
}

class _NodeCard extends StatelessWidget {
  const _NodeCard({
    required this.node,
    required this.selected,
    required this.connectSource,
    required this.onTap,
    required this.onDrag,
  });

  final WorkflowNode node;
  final bool selected;
  final bool connectSource;
  final VoidCallback onTap;
  final void Function(double dx, double dy) onDrag;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final descriptor = ComponentRegistry.find(node.componentId);
    final customName = WorkflowNodeTemplates.displayNameOf(node.props);
    final label = customName ?? descriptor?.label ?? node.componentId;

    return GestureDetector(
      onTap: onTap,
      onPanUpdate: (details) => onDrag(details.delta.dx, details.delta.dy),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        width: WorkflowBuilderCanvas.nodeWidth,
        height: WorkflowBuilderCanvas.nodeHeight,
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        decoration: BoxDecoration(
          color: selected
              ? colorScheme.primaryContainer
              : colorScheme.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: connectSource
                ? colorScheme.tertiary
                : selected
                    ? colorScheme.primary
                    : colorScheme.outlineVariant,
            width: selected || connectSource ? 2 : 1,
          ),
        ),
        child: Opacity(
          opacity: node.enabled ? 1 : 0.45,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              Text(
                node.componentId,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
              ),
              const Spacer(),
              Text(
                node.id,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontSize: 10,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EdgePainter extends CustomPainter {
  _EdgePainter({
    required this.nodes,
    required this.edges,
    required this.selectedEdgeId,
    required this.colorScheme,
  });

  final List<WorkflowNode> nodes;
  final List<WorkflowEdge> edges;
  final String? selectedEdgeId;
  final ColorScheme colorScheme;

  static Offset _center(WorkflowNode n) => Offset(
        n.x + WorkflowBuilderCanvas.nodeWidth / 2,
        n.y + WorkflowBuilderCanvas.nodeHeight / 2,
      );

  @override
  void paint(Canvas canvas, Size size) {
    final byId = {for (final n in nodes) n.id: n};
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    for (final edge in edges) {
      final from = byId[edge.fromNodeId];
      final to = byId[edge.toNodeId];
      if (from == null || to == null) continue;
      final a = _center(from);
      final b = _center(to);
      final selected = edge.id == selectedEdgeId;
      paint.color = selected ? colorScheme.primary : colorScheme.outline;
      paint.strokeWidth = selected ? 3 : 2;
      canvas.drawLine(a, b, paint);
      _drawArrow(canvas, a, b, paint.color);

      if (edge.label != null && edge.label!.isNotEmpty) {
        final mid = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2 - 10);
        final tp = TextPainter(
          text: TextSpan(
            text: edge.label,
            style: TextStyle(
              color: colorScheme.onSurfaceVariant,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, mid - Offset(tp.width / 2, tp.height / 2));
      }
    }
  }

  void _drawArrow(Canvas canvas, Offset a, Offset b, Color color) {
    final dir = b - a;
    final len = dir.distance;
    if (len < 1) return;
    final unit = dir / len;
    final tip = b - unit * (WorkflowBuilderCanvas.nodeWidth * 0.28);
    final ortho = Offset(-unit.dy, unit.dx);
    final path = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(
        tip.dx - unit.dx * 10 + ortho.dx * 5,
        tip.dy - unit.dy * 10 + ortho.dy * 5,
      )
      ..lineTo(
        tip.dx - unit.dx * 10 - ortho.dx * 5,
        tip.dy - unit.dy * 10 - ortho.dy * 5,
      )
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _EdgePainter oldDelegate) {
    return oldDelegate.nodes != nodes ||
        oldDelegate.edges != edges ||
        oldDelegate.selectedEdgeId != selectedEdgeId;
  }
}
