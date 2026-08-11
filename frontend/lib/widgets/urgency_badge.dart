import 'package:flutter/material.dart';

import '../themes/app_theme.dart';

class UrgencyBadge extends StatelessWidget {
  const UrgencyBadge({
    super.key,
    required this.urgency,
    this.isCompact = false,
  });

  final String urgency;
  final bool isCompact;

  Color get _color => switch (urgency.toLowerCase()) {
    'emergency' => AppTheme.emergencyRed,
    'urgent' => AppTheme.urgentOrange,
    _ => AppTheme.routineGreen,
  };

  Color get _bgColor => switch (urgency.toLowerCase()) {
    'emergency' => const Color(0xFFFFEBEE),
    'urgent' => const Color(0xFFFFF3E0),
    _ => const Color(0xFFE0F2F1),
  };

  IconData get _icon => switch (urgency.toLowerCase()) {
    'emergency' => Icons.warning_rounded,
    'urgent' => Icons.error_outline_rounded,
    _ => Icons.check_circle_outline_rounded,
  };

  String get _label => switch (urgency.toLowerCase()) {
    'emergency' => 'Emergency',
    'urgent' => 'Urgent Care',
    _ => 'Routine',
  };

  @override
  Widget build(BuildContext context) {
    if (isCompact) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: _bgColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _color.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_icon, size: 14, color: _color),
            const SizedBox(width: 4),
            Text(
              _label,
              style: TextStyle(
                color: _color,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: _bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _color.withValues(alpha: 0.3), width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_icon, size: 18, color: _color),
          const SizedBox(width: 8),
          Text(
            _label,
            style: TextStyle(
              color: _color,
              fontSize: 14,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}
