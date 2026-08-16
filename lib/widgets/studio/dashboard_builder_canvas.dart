import 'package:flutter/material.dart';

import '../../models/configuration/configuration_sections.dart';
import '../../studio/component_registry.dart';
import '../../studio/dashboard_canvas_controller.dart';
import '../../studio/dashboard_grid_math.dart';

/// Interactive 12-column canvas for in-memory dashboard layout editing.
class DashboardBuilderCanvas extends StatelessWidget {
  const DashboardBuilderCanvas({
    super.key,
    required this.controller,
    this.rowHeight = 36,
    this.minRows = 10,
  });

  final DashboardCanvasController controller;
  final double rowHeight;
  final int minRows;

  int _rowCount(List<DashboardComponentLayout> layout) {
    var maxBottom = minRows;
    for (final item in layout) {
      final bottom = item.y + item.height;
      if (bottom > maxBottom) maxBottom = bottom;
    }
    return maxBottom + 2;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final rows = _rowCount(controller.layout);
            final height = rows * rowHeight;
            final colW = width / DashboardGridMath.columns;

            return DragTarget<String>(
              onWillAcceptWithDetails: (details) =>
                  controller.canAdd(details.data),
              onAcceptWithDetails: (details) {
                if (!controller.canAdd(details.data)) return;
                final box = context.findRenderObject() as RenderBox?;
                if (box == null) return;
                final local = box.globalToLocal(details.offset);
                final x = DashboardGridMath.pxToCol(local.dx, width);
                final y = DashboardGridMath.pxToRow(local.dy, rowHeight);
                if (!controller.addComponent(details.data)) return;
                controller.moveSelected(toX: x, toY: y);
              },
              builder: (context, candidate, _) {
                return SingleChildScrollView(
                  child: Container(
                    width: width,
                    height: height,
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: candidate.isNotEmpty
                            ? colorScheme.primary
                            : colorScheme.outlineVariant,
                        width: candidate.isNotEmpty ? 2 : 1,
                      ),
                    ),
                    child: Stack(
                      children: [
                        for (var c = 1; c < DashboardGridMath.columns; c++)
                          Positioned(
                            left: colW * c,
                            top: 0,
                            bottom: 0,
                            child: Container(
                              width: 1,
                              color: colorScheme.outlineVariant.withValues(
                                alpha: 0.45,
                              ),
                            ),
                          ),
                        for (var r = 1; r < rows; r++)
                          Positioned(
                            top: rowHeight * r,
                            left: 0,
                            right: 0,
                            child: Container(
                              height: 1,
                              color: colorScheme.outlineVariant.withValues(
                                alpha: 0.35,
                              ),
                            ),
                          ),
                        for (var i = 0; i < controller.layout.length; i++)
                          _CanvasTile(
                            index: i,
                            item: controller.layout[i],
                            selected: controller.selectedIndex == i,
                            colW: colW,
                            rowHeight: rowHeight,
                            canvasWidth: width,
                            controller: controller,
                          ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

class _CanvasTile extends StatefulWidget {
  const _CanvasTile({
    required this.index,
    required this.item,
    required this.selected,
    required this.colW,
    required this.rowHeight,
    required this.canvasWidth,
    required this.controller,
  });

  final int index;
  final DashboardComponentLayout item;
  final bool selected;
  final double colW;
  final double rowHeight;
  final double canvasWidth;
  final DashboardCanvasController controller;

  @override
  State<_CanvasTile> createState() => _CanvasTileState();
}

class _CanvasTileState extends State<_CanvasTile> {
  DashboardComponentLayout? _origin;
  Offset _accum = Offset.zero;
  bool _resizing = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final item = widget.item;
    final left = DashboardGridMath.colToPx(item.x, widget.canvasWidth);
    final top = DashboardGridMath.rowToPx(item.y, widget.rowHeight);
    final w = widget.colW * item.width;
    final h = widget.rowHeight * item.height;
    final label = () {
      final override = item.titleOverride?.trim();
      if (override != null && override.isNotEmpty) return override;
      return ComponentRegistry.find(item.componentId)?.label ??
          item.componentId;
    }();

    return Positioned(
      left: left,
      top: top,
      width: w,
      height: h,
      child: Opacity(
        opacity: item.visible ? 1.0 : 0.45,
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => widget.controller.select(widget.index),
                onPanStart: (_) {
                  widget.controller.select(widget.index);
                  _origin = item;
                  _accum = Offset.zero;
                  _resizing = false;
                },
                onPanUpdate: (d) {
                  if (_resizing || _origin == null) return;
                  _accum += d.delta;
                  final colDelta = (_accum.dx / widget.colW).round();
                  final rowDelta = (_accum.dy / widget.rowHeight).round();
                  widget.controller.moveSelected(
                    toX: _origin!.x + colDelta,
                    toY: _origin!.y + rowDelta,
                  );
                },
                onPanEnd: (_) {
                  _origin = null;
                  _accum = Offset.zero;
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 100),
                  margin: const EdgeInsets.all(2),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: widget.selected
                        ? colorScheme.primaryContainer
                        : colorScheme.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: widget.selected
                          ? colorScheme.primary
                          : colorScheme.outlineVariant,
                      width: widget.selected ? 2 : 1,
                    ),
                  ),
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
                        item.componentId,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: (_) {
                  widget.controller.select(widget.index);
                  _origin = item;
                  _accum = Offset.zero;
                  _resizing = true;
                },
                onPanUpdate: (d) {
                  if (!_resizing || _origin == null) return;
                  _accum += d.delta;
                  final dw = (_accum.dx / widget.colW).round();
                  final dh = (_accum.dy / widget.rowHeight).round();
                  widget.controller.resizeSelected(
                    width: _origin!.width + dw,
                    height: _origin!.height + dh,
                  );
                },
                onPanEnd: (_) {
                  _origin = null;
                  _accum = Offset.zero;
                  _resizing = false;
                },
                child: MouseRegion(
                  cursor: SystemMouseCursors.resizeUpLeftDownRight,
                  child: Container(
                    width: 18,
                    height: 18,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colorScheme.primary,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(6),
                        bottomRight: Radius.circular(8),
                      ),
                    ),
                    child: Icon(
                      Icons.south_east,
                      size: 12,
                      color: colorScheme.onPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
