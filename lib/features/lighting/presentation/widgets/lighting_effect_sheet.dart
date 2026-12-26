import 'package:flutter/material.dart';
import 'package:mechanix_settings/core/widgets/selection_sheet.dart';
import 'package:mechanix_settings/features/lighting/data/models/lighting_effect.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:widgets/widgets.dart';

String lightingEffectName(AppLocalizations l10n, LightingEffectKind kind) =>
    switch (kind) {
      LightingEffectKind.solid => l10n.lightingEffectSolid,
      LightingEffectKind.segments => l10n.lightingEffectSegments,
      LightingEffectKind.gradient => l10n.lightingEffectGradient,
      LightingEffectKind.breathing => l10n.lightingEffectBreathing,
      LightingEffectKind.shift => l10n.lightingEffectShift,
      LightingEffectKind.wave => l10n.lightingEffectWave,
      LightingEffectKind.rainbow => l10n.lightingEffectRainbow,
      LightingEffectKind.custom => l10n.lightingEffectCustom,
    };

String _description(AppLocalizations l10n, LightingEffectKind kind) =>
    switch (kind) {
      LightingEffectKind.solid => l10n.lightingEffectSolidHint,
      LightingEffectKind.segments => l10n.lightingEffectSegmentsHint,
      LightingEffectKind.gradient => l10n.lightingEffectGradientHint,
      LightingEffectKind.breathing => l10n.lightingEffectBreathingHint,
      LightingEffectKind.shift => l10n.lightingEffectShiftHint,
      LightingEffectKind.wave => l10n.lightingEffectWaveHint,
      LightingEffectKind.rainbow => l10n.lightingEffectRainbowHint,
      LightingEffectKind.custom => l10n.lightingEffectCustomHint,
    };

/// The list of effects; choosing one applies it at once (the sheet stays open until dismissed).
class LightingEffectSheet extends StatefulWidget {
  final LightingEffectKind selected;
  final ValueChanged<LightingEffectKind> onSelect;

  const LightingEffectSheet({
    super.key,
    required this.selected,
    required this.onSelect,
  });

  static Future<void> show(
    BuildContext context, {
    required LightingEffectKind selected,
    required ValueChanged<LightingEffectKind> onSelect,
  }) {
    return MechanixBottomSheet.showModal<void>(
      context: context,
      showDragHandle: true,
      builder: (_) =>
          LightingEffectSheet(selected: selected, onSelect: onSelect),
    );
  }

  @override
  State<LightingEffectSheet> createState() => _LightingEffectSheetState();
}

class _LightingEffectSheetState extends State<LightingEffectSheet> {
  late LightingEffectKind _selected = widget.selected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SelectionSheet(
      title: l10n.lightingEffect,
      options: [
        for (final kind in [
          ...LightingEffectKind.editable,
          if (_selected == LightingEffectKind.custom) LightingEffectKind.custom,
        ])
          SelectionOption(
            key: ValueKey('lighting_effect_${kind.name}'),
            label: lightingEffectName(l10n, kind),
            supportingText: _description(l10n, kind),
            isSelected: kind == _selected,
            enabled: kind != LightingEffectKind.custom,
            onSelect: () {
              setState(() => _selected = kind);
              widget.onSelect(kind);
            },
          ),
      ],
    );
  }
}
