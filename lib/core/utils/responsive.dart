import 'package:flutter/material.dart';

/// Responsive helpers so the same screens adapt to phones, tablets,
/// laptops/desktops (wide layouts use rails + two-pane grids).
class Responsive {
  static bool isPhone(BuildContext c) => MediaQuery.of(c).size.width < 640;
  static bool isTablet(BuildContext c) =>
      MediaQuery.of(c).size.width >= 640 && MediaQuery.of(c).size.width < 1100;
  static bool isDesktop(BuildContext c) => MediaQuery.of(c).size.width >= 1100;

  static int gridColumns(BuildContext c, {int phone = 2, int tablet = 3, int desktop = 5}) {
    if (isDesktop(c)) return desktop;
    if (isTablet(c)) return tablet;
    return phone;
  }

  static double maxContentWidth(BuildContext c) => isDesktop(c) ? 1400 : double.infinity;
}
