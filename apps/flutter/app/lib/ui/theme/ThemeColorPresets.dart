// ignore_for_file: file_names

import 'package:operit_ui/operit_ui.dart';

class ThemeColorPreset {
  const ThemeColorPreset({
    required this.id,
    required this.primaryColor,
    required this.secondaryColor,
    required this.useCustomColors,
  });

  final String id;
  final int? primaryColor;
  final int? secondaryColor;
  final bool useCustomColors;
}

const List<ThemeColorPreset> themeColorPresets = <ThemeColorPreset>[
  ThemeColorPreset(
    id: 'default',
    primaryColor: null,
    secondaryColor: null,
    useCustomColors: false,
  ),
  ThemeColorPreset(
    id: 'leaf',
    primaryColor: 0xFF111111,
    secondaryColor: 0xFF424242,
    useCustomColors: true,
  ),
  ThemeColorPreset(
    id: 'sky',
    primaryColor: 0xFF111111,
    secondaryColor: 0xFF757575,
    useCustomColors: true,
  ),
  ThemeColorPreset(
    id: 'matcha',
    primaryColor: 0xFF111111,
    secondaryColor: 0xFFBDBDBD,
    useCustomColors: true,
  ),
  ThemeColorPreset(
    id: 'ember',
    primaryColor: 0xFF111111,
    secondaryColor: 0xFFF5F5F5,
    useCustomColors: true,
  ),
  ThemeColorPreset(
    id: 'rose',
    primaryColor: 0xFF424242,
    secondaryColor: 0xFF111111,
    useCustomColors: true,
  ),
];

ThemeColorPreset? themeColorPresetForSnapshot(
  ThemePreferenceSnapshot snapshot,
) {
  if (!snapshot.useCustomColors) return themeColorPresets.first;
  for (final preset in themeColorPresets) {
    if (preset.useCustomColors &&
        preset.primaryColor == snapshot.customPrimaryColor &&
        preset.secondaryColor == snapshot.customSecondaryColor) {
      return preset;
    }
  }
  return null;
}
