import 'package:flutter/material.dart';

class Responsive {
  static bool isWide(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= 768;

  static EdgeInsets pagePadding(BuildContext context) =>
      EdgeInsets.symmetric(
        horizontal: isWide(context) ? 48 : 20,
        vertical: 20,
      );

  static double contentWidth(BuildContext context) =>
      isWide(context) ? 680 : double.infinity;
}
