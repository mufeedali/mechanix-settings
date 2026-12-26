import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/constants/icons.dart';
import 'package:mechanix_settings/core/widgets/selection_sheet.dart';
import 'package:mechanix_settings/features/sleep/blocs/sleep_bloc.dart';
import 'package:mechanix_settings/generated/power.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:widgets/widgets.dart';

const _tilePadding = EdgeInsets.symmetric(vertical: 18, horizontal: 24);

class SleepScreen extends StatelessWidget {
  const SleepScreen({super.key});

  static String powerKeyName(AppLocalizations l10n, SleepPowerKey v) =>
      switch (v) {
        SleepPowerKey.screenOff => l10n.sleepPowerKeyScreenOff,
        SleepPowerKey.sleep => l10n.sleepPowerKeySleep,
      };

  void _pickPowerKey(BuildContext context, SleepState state) {
    final l10n = AppLocalizations.of(context)!;
    final bloc = context.read<SleepBloc>();
    MechanixBottomSheet.showModal<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SelectionSheet(
        title: l10n.sleepPowerKey,
        message: l10n.sleepPowerKeyHint,
        options: [
          for (final v in SleepPowerKey.values)
            SelectionOption(
              key: ValueKey('power_key_${v.value}'),
              label: powerKeyName(l10n, v),
              isSelected: v == state.powerKey,
              onSelect: () {
                bloc.add(PowerKeySelected(v));
                Navigator.of(sheet).pop();
              },
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final hintStyle = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return BlocListener<SleepBloc, SleepState>(
      listenWhen: (a, b) => b.failed && !a.failed,
      listener: (context, _) => ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.sleepSetFailed))),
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
            l10n.sleep.toUpperCase(),
            style: theme.textTheme.headlineSmall!.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
          backgroundColor: Colors.transparent,
        ),
        body: BlocBuilder<SleepBloc, SleepState>(
          builder: (context, state) {
            if (!state.loaded) {
              return const Center(child: CircularProgressIndicator());
            }
            final bloc = context.read<SleepBloc>();
            return SingleChildScrollView(
              child: Column(
                spacing: 8,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MechanixListTile(
                    key: const ValueKey('sleep_power_key'),
                    contentPadding: _tilePadding,
                    labelText: l10n.sleepPowerKey,
                    onTap: () => _pickPowerKey(context, state),
                    trailingWidgets: [
                      Text(
                        powerKeyName(l10n, state.powerKey),
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  MechanixListTile(
                    contentPadding: _tilePadding,
                    labelText: l10n.sleepWhenIdle,
                    onTap: () =>
                        bloc.add(SleepWhenIdleToggled(!state.whenIdle)),
                    trailingWidgets: [
                      MechanixSwitch(
                        key: const ValueKey('sleep_when_idle'),
                        value: state.whenIdle,
                        onChanged: (v) => bloc.add(SleepWhenIdleToggled(v)),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      state.suspends
                          ? l10n.sleepWhenIdleHint
                          : l10n.sleepNoSuspendHint,
                      style: hintStyle,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
