import '../models/configuration/configuration_sections.dart';

/// Pure grid helpers for the 12-column Dashboard Builder Canvas.
abstract final class DashboardGridMath {
  static const columns = 12;
  static const minSpan = 1;

  /// Clamps a layout cell to the canvas bounds.
  static DashboardComponentLayout clamp(DashboardComponentLayout item) {
    var width = item.width.clamp(minSpan, columns);
    var height = item.height < minSpan ? minSpan : item.height;
    var x = item.x;
    var y = item.y;
    if (x < 0) x = 0;
    if (y < 0) y = 0;
    if (x + width > columns) x = columns - width;
    return item.copyWith(x: x, y: y, width: width, height: height);
  }

  /// Converts a horizontal pixel offset to column units.
  static int pxToCol(double px, double canvasWidth) {
    if (canvasWidth <= 0) return 0;
    final colW = canvasWidth / columns;
    return (px / colW).floor().clamp(0, columns - 1);
  }

  /// Converts a vertical pixel offset to row units.
  static int pxToRow(double px, double rowHeight) {
    if (rowHeight <= 0) return 0;
    final row = (px / rowHeight).floor();
    return row < 0 ? 0 : row;
  }

  static double colToPx(int col, double canvasWidth) =>
      (canvasWidth / columns) * col;

  static double rowToPx(int row, double rowHeight) => rowHeight * row;

  /// First free origin for a new [width]×[height] block (scan rows).
  static ({int x, int y}) findOpenSlot({
    required List<DashboardComponentLayout> layout,
    required int width,
    required int height,
    int maxRows = 24,
  }) {
    final w = width.clamp(minSpan, columns);
    final h = height < minSpan ? minSpan : height;
    for (var y = 0; y < maxRows; y++) {
      for (var x = 0; x <= columns - w; x++) {
        final candidate = DashboardComponentLayout(
          componentId: '_probe',
          x: x,
          y: y,
          width: w,
          height: h,
        );
        if (!_overlapsAny(candidate, layout)) {
          return (x: x, y: y);
        }
      }
    }
    return (x: 0, y: maxRows);
  }

  static bool _overlapsAny(
    DashboardComponentLayout candidate,
    List<DashboardComponentLayout> layout,
  ) {
    for (final other in layout) {
      if (_overlaps(candidate, other)) return true;
    }
    return false;
  }

  static bool _overlaps(
    DashboardComponentLayout a,
    DashboardComponentLayout b,
  ) {
    final aRight = a.x + a.width;
    final aBottom = a.y + a.height;
    final bRight = b.x + b.width;
    final bBottom = b.y + b.height;
    return a.x < bRight && aRight > b.x && a.y < bBottom && aBottom > b.y;
  }
}
