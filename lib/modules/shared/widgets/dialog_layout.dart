import 'package:flutter/material.dart';

const EdgeInsets kWideDialogInsetPadding = EdgeInsets.symmetric(
  horizontal: 24,
  vertical: 24,
);

Widget dialogWideContent(
  BuildContext context,
  Widget child, {
  double maxWidth = 760,
}) {
  final screenWidth = MediaQuery.sizeOf(context).width;
  final targetWidth = (screenWidth * 0.72).clamp(320.0, maxWidth).toDouble();
  return SizedBox(width: targetWidth, child: child);
}
