/// Responsive grid column counts for table layouts on different screen widths.
class GridLayoutHelper {
  static int tableCrossAxisCount(double width) {
    if (width >= 1200) return 6;
    if (width >= 900) return 5;
    if (width >= 600) return 4;
    return 3;
  }
}
