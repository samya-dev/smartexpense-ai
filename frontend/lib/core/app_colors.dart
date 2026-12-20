import 'package:flutter/material.dart';

import 'app_theme.dart';

// Legacy compatibility aliases; new code should use MizaColors/AppTheme.
class AppColors {
  static const primary = MizaColors.primary;
  static const primarySoft = MizaColors.primary;
  static const secondary = MizaColors.secondary;
  static const secondaryDeep = MizaColors.primary;
  static const warning = MizaColors.warning;
  static const error = MizaColors.error;
  static const success = MizaColors.success;
  static const food = MizaColors.catFood;
  static const transport = MizaColors.catTransport;
  static const studies = MizaColors.catStudies;
  static const housing = MizaColors.catHousing;
  static const leisure = MizaColors.catLeisure;
  static const health = MizaColors.catHealth;
  static const other = MizaColors.catOther;

  static const dark = MizaColors.darkSurface;
  static const darkCard = MizaColors.darkCard;
  static const darkElevated = MizaColors.darkElevated;
  static const darkText = MizaColors.darkText;
  static const darkMuted = MizaColors.darkMuted;
  static const darkOutline = MizaColors.darkOutline;

  static const light = MizaColors.lightSurface;
  static const lightCard = MizaColors.lightCard;
  static const lightElevated = MizaColors.lightElevated;
  static const lightText = MizaColors.lightText;
  static const lightMuted = MizaColors.lightMuted;
  static const lightOutline = MizaColors.lightOutline;

  static Color category(String value) => MizaColors.forCategory(value);
}
