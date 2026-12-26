import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/constants/icons.dart';
import 'package:mechanix_settings/features/lighting/blocs/lighting_bloc.dart';
import 'package:mechanix_settings/features/lighting/blocs/lighting_event.dart';
import 'package:mechanix_settings/features/lighting/blocs/lighting_state.dart';
import 'package:mechanix_settings/features/lighting/data/models/lighting.dart';
import 'package:mechanix_settings/features/lighting/data/models/lighting_effect.dart';
import 'package:mechanix_settings/features/lighting/presentation/widgets/lighting_color_picker.dart';
import 'package:mechanix_settings/features/lighting/presentation/widgets/lighting_effect_sheet.dart';
import 'package:mechanix_settings/features/lighting/presentation/widgets/lighting_ring.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:widgets/widgets.dart';

class LightingScreen extends StatefulWidget {
  const LightingScreen({super.key});

  @override
  State<LightingScreen> createState() => _LightingScreenState();
}

class _LightingScreenState extends State<LightingScreen> {
  @override
  void initState() {
    super.initState();
    context.read<LightingBloc>().add(const LightingRefreshed());
  }

  static String errorMessage(AppLocalizations l10n, LightingError error) =>
      switch (error) {
        LightingError.loadFailed => l10n.failedToGetLighting,
        LightingError.updateFailed => l10n.failedToUpdateLighting,
        LightingError.notAllowed => l10n.lightingNotAllowed,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return BlocListener<LightingBloc, LightingState>(
      listenWhen: (previous, current) =>
          current.error != null && current.error != previous.error,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage(l10n, state.error!)),
            backgroundColor: theme.colorScheme.error,
          ),
        );
      },
      child: Scaffold(
        backgroundColor: theme.colorScheme.surfaceContainerLowest,
        appBar: MechanixAppBar.small(
          primary: false,
          leading: MechanixIconButton.standard(
            size: IconButtonSize.small,
            icon: ImageIcon(
              const AssetImage(SettingIcons.back),
              color: theme.colorScheme.onSurface,
            ),
            onPressed: () => Navigator.pop(context),
          ),
          titleSpacing: 0,
          leadingWidth: 48,
          title: Text(
            l10n.lightingSettings.toUpperCase(),
            style: theme.textTheme.headlineSmall!.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
          backgroundColor: Colors.transparent,
        ),
        body: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(
            scrollbars: false,
            dragDevices: {PointerDeviceKind.touch, PointerDeviceKind.mouse},
          ),
          child: BlocBuilder<LightingBloc, LightingState>(
            builder: (context, state) {
              final settings = state.settings;
              final bloc = context.read<LightingBloc>();
              final zones = settings.linked
                  ? settings.zones.take(1).toList()
                  : settings.zones;

              return SingleChildScrollView(
                child: Column(
                  spacing: 8,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SwitchTile(
                      key: const ValueKey('lighting_enabled_tile'),
                      label: l10n.lightingEnabled,
                      value: settings.enabled,
                      onChanged: (v) => bloc.add(LightingEnabledChanged(v)),
                    ),
                    if (settings.zones.length > 1)
                      _SwitchTile(
                        key: const ValueKey('lighting_linked_tile'),
                        label: l10n.lightingLinked,
                        value: settings.linked,
                        onChanged: (v) => bloc.add(LightingLinkedChanged(v)),
                      ),
                    _SwitchTile(
                      key: const ValueKey('lighting_follow_tile'),
                      label: l10n.lightingFollowDisplay,
                      value: settings.followDisplay,
                      onChanged: (v) =>
                          bloc.add(LightingFollowDisplayChanged(v)),
                    ),
                    for (final zone in zones)
                      _ZoneSection(
                        key: ValueKey('lighting_zone_${zone.id}'),
                        zone: zone,
                        title: settings.linked ? null : zone.label,
                        enabled: settings.enabled,
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SwitchTile extends StatelessWidget {
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SwitchTile({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return MechanixListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 24),
      height: 76,
      labelText: label,
      trailingWidgets: [
        MechanixSwitch(
          value: value,
          labelOn: l10n.onToggle,
          labelOff: l10n.offToggle,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

/// Brightness and effect of one zone (or of all of them while linked).
class _ZoneSection extends StatefulWidget {
  final LightingZone zone;
  final String? title;
  final bool enabled;

  const _ZoneSection({
    super.key,
    required this.zone,
    this.title,
    required this.enabled,
  });

  @override
  State<_ZoneSection> createState() => _ZoneSectionState();
}

class _ZoneSectionState extends State<_ZoneSection> {
  /// The segment the per-light colour picker edits.
  int _segment = 0;

  LightingZone get zone => widget.zone;

  void _setEffect(LightingEffect effect) =>
      context.read<LightingBloc>().add(LightingEffectChanged(zone.id, effect));

  Widget _heading(ThemeData theme, String text) => MechanixListTile(
    contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 24),
    labelText: text,
  );

  Widget _picker(int index) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24),
    child: LightingColorPicker(
      color: index < zone.effect.colors.length
          ? zone.effect.colors[index]
          : zone.effect.primary,
      enabled: widget.enabled,
      onChanged: (c) => _setEffect(zone.effect.withColor(index, c)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final bloc = context.read<LightingBloc>();
    final effect = zone.effect;
    final kind = effect.kind;
    final segments = zone.segments.length;
    final segment = _segment.clamp(0, segments - 1);

    return Column(
      spacing: 8,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.title != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: Text(
              widget.title!.toUpperCase(),
              style: theme.textTheme.labelLarge!.copyWith(
                color: theme.colorScheme.onPrimaryFixed,
              ),
            ),
          ),
        MechanixListTile(
          contentPadding: const EdgeInsets.symmetric(
            vertical: 18,
            horizontal: 24,
          ),
          labelText: l10n.brightness,
          trailingWidgets: [
            Text(
              '${(zone.brightness * 100 / 255).round()} %',
              style: theme.textTheme.titleMedium!.copyWith(
                color: theme.colorScheme.onPrimary,
                fontFamily: MechanixFontFamily.geistMono,
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: MechanixSlider(
            value: (zone.brightness / 255).clamp(0.0, 1.0),
            min: 0,
            max: 1,
            size: MechanixSliderSize.medium,
            showValueLabel: false,
            // A null callback disables the slider while the lights are off.
            onChanged: widget.enabled
                ? (v) => bloc.add(
                    LightingBrightnessChanged(zone.id, (v * 255).round()),
                  )
                : null,
          ),
        ),
        MechanixListTile(
          key: ValueKey('lighting_effect_tile_${zone.id}'),
          contentPadding: const EdgeInsets.only(
            left: 24,
            right: 8,
            top: 4,
            bottom: 4,
          ),
          height: 60,
          enabled: widget.enabled,
          labelText: l10n.lightingEffect,
          onTap: () => LightingEffectSheet.show(
            context,
            selected: kind,
            onSelect: (k) =>
                _setEffect(zone.effect.asKind(k, segments: segments)),
          ),
          trailingWidgets: [
            Text(
              lightingEffectName(l10n, kind),
              style: theme.textTheme.titleLarge!.copyWith(
                color: theme.colorScheme.onPrimaryFixed,
              ),
            ),
            MechanixIconButton.standard(
              type: IconButtonType.rounded,
              icon: ImageIcon(
                const AssetImage(SettingIcons.caretRight),
                color: theme.colorScheme.onSurface,
                size: 20,
              ),
              onPressed: widget.enabled
                  ? () => LightingEffectSheet.show(
                      context,
                      selected: kind,
                      onSelect: (k) =>
                          _setEffect(zone.effect.asKind(k, segments: segments)),
                    )
                  : null,
            ),
          ],
        ),
        // The effect's own controls.
        if (kind.colorCount == 1) ...[
          _heading(theme, l10n.lightingColor),
          _picker(0),
        ],
        if (kind.colorCount == 2) ...[
          _heading(theme, l10n.lightingFirstColor),
          _picker(0),
          _heading(theme, l10n.lightingSecondColor),
          _picker(1),
        ],
        if (kind == LightingEffectKind.segments) ...[
          _heading(theme, l10n.lightingLight(segment + 1, segments)),
          Center(
            child: LightingRing(
              positions: zone.segments,
              colors: effect.colors,
              selected: segment,
              enabled: widget.enabled,
              onSelect: (i) => setState(() => _segment = i),
            ),
          ),
          _picker(segment),
        ],
        if (kind == LightingEffectKind.custom)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              l10n.lightingEffectCustomHint,
              style: theme.textTheme.bodyLarge!.copyWith(
                color: theme.colorScheme.onPrimaryFixed,
              ),
            ),
          ),
        if (kind.isAnimated && kind != LightingEffectKind.custom) ...[
          _heading(theme, l10n.lightingSpeed),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: MechanixSlider(
              key: ValueKey('lighting_speed_${zone.id}'),
              value: LightingEffect.speedForPeriod(effect.periodMs),
              min: 0,
              max: 1,
              size: MechanixSliderSize.medium,
              showValueLabel: false,
              onChanged: widget.enabled
                  ? (v) => _setEffect(
                      effect.withPeriod(LightingEffect.periodForSpeed(v)),
                    )
                  : null,
            ),
          ),
        ],
        if (kind.isAnimated)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
            child: Text(
              l10n.lightingAnimatedBattery,
              style: theme.textTheme.bodyMedium!.copyWith(
                color: theme.colorScheme.onPrimaryFixed,
              ),
            ),
          ),
      ],
    );
  }
}
