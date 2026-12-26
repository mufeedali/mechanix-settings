import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/theme/app_theme.dart';
import 'package:mechanix_settings/core/widgets/custom_toggle.dart';
import 'package:mechanix_settings/features/battery/blocs/battery_bloc.dart';
import 'package:mechanix_settings/features/battery/blocs/battery_state.dart';
import 'package:mechanix_settings/features/battery/blocs/battery_event.dart';
import 'package:mechanix_settings/features/battery/data/models/enums.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';

class BatterySaverCard extends StatelessWidget {
  const BatterySaverCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    // Only with a power profiles service that offers power-saver (power-profiles-daemon or a
    // device's own, such as armada-powerd); without one the toggle could only fail.
    return BlocSelector<BatteryBloc, BatteryState, (PowerProfileMode?, bool)>(
      selector: (state) => (
        state.performanceMode,
        state.availableBatteryModes.contains(PowerProfileMode.powerSaver.value),
      ),
      builder: (context, selected) {
        final (performanceMode, available) = selected;
        if (!available) return const SizedBox.shrink();
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.backgroundVariantDark,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.batterySaver,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: AppColors.onSurface,
                  fontSize: 18,
                ),
              ),
              CustomToggle(
                value: performanceMode == PowerProfileMode.powerSaver,
                onChanged: (value) {
                  context.read<BatteryBloc>().add(ToggleBatterySaver(value));
                },
                l10n: l10n,
              ),
            ],
          ),
        );
      },
    );
  }
}
