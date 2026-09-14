import 'package:flutter/material.dart';

abstract final class YachtResponsive {
  static bool isTablet(BuildContext context) {
    return MediaQuery.sizeOf(context).shortestSide >= 600;
  }

  static double scale(BuildContext context) => isTablet(context) ? 1.15 : 1.0;

  static double value(BuildContext context, double phoneValue) {
    return phoneValue * scale(context);
  }
}
