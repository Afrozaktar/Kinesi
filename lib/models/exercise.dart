/// Lightweight exercise tile model for home and workout pickers.
library;

import 'package:flutter/material.dart';

/// One selectable exercise in the UI (availability, icon, optional subtitle).
class Exercise {
  const Exercise({
    required this.id,
    required this.name,
    required this.icon,
    required this.available,
    this.subtitle,
    this.iconBuilder,
  });

  final String id;
  final String name;
  final IconData icon;
  final bool available;
  final String? subtitle;

  /// Optional custom icon (for example a drawn push-up figure). When set it is
  /// used instead of [icon], which stays as the fallback.
  final Widget Function(Color color, double size)? iconBuilder;
}