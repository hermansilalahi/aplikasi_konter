import 'package:flutter/material.dart';
import '../core/app_colors.dart';

class CustomLabel extends StatelessWidget {
  final String text;
  final bool isBold;

  const CustomLabel({super.key, required this.text, this.isBold = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          color: AppColors.textWhite,
          fontSize: 13,
          fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
        ),
      ),
    );
  }
}
