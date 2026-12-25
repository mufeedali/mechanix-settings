import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/constants/icons.dart';
import 'package:mechanix_settings/features/lighting/blocs/lighting_bloc.dart';
import 'package:mechanix_settings/features/lighting/blocs/lighting_event.dart';
import 'package:mechanix_settings/features/lighting/blocs/lighting_state.dart';
import 'package:mechanix_settings/features/lighting/data/models/lighting.dart';
import 'package:mechanix_settings/features/lighting/presentation/widgets/lighting_color_picker.dart';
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

/// Brightness and colour of one zone (or of all of them while linked).
class _ZoneSection extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final bloc = context.read<LightingBloc>();

    return Column(
      spacing: 8,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: Text(
              title!.toUpperCase(),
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
            onChanged: enabled
                ? (v) => bloc.add(
                    LightingZoneChanged(zone.id, brightness: (v * 255).round()),
                  )
                : null,
          ),
        ),
        MechanixListTile(
          contentPadding: const EdgeInsets.symmetric(
            vertical: 18,
            horizontal: 24,
          ),
          labelText: l10n.lightingColor,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: LightingColorPicker(
            color: zone.color,
            enabled: enabled,
            onChanged: (c) => bloc.add(LightingZoneChanged(zone.id, color: c)),
          ),
        ),
      ],
    );
  }
}
