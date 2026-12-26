import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/constants/icons.dart';
import 'package:mechanix_settings/features/lock_screen/blocs/lock_screen_bloc.dart';
import 'package:mechanix_settings/features/lock_screen/blocs/lock_screen_event.dart';
import 'package:mechanix_settings/features/lock_screen/blocs/lock_screen_state.dart';
import 'package:mechanix_settings/features/lock_screen/presentation/widgets/pin_entry_sheet.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:widgets/widgets.dart';

class LockScreenScreen extends StatelessWidget {
  const LockScreenScreen({super.key});

  static String errorMessage(AppLocalizations l10n, LockScreenError error) =>
      switch (error) {
        LockScreenError.notAuthorized => l10n.lockScreenNotAuthorized,
        LockScreenError.invalidPin => l10n.lockScreenInvalidPin,
        LockScreenError.pinChangeFailed => l10n.lockScreenChangeFailed,
        LockScreenError.settingFailed => l10n.lockScreenSettingFailed,
      };

  Future<void> _setPin(BuildContext context) async {
    final bloc = context.read<LockScreenBloc>();
    final pin = await PinEntrySheet.show(context);
    if (pin != null) bloc.add(PinSetRequested(pin));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    const tilePadding = EdgeInsets.symmetric(vertical: 18, horizontal: 24);

    return BlocListener<LockScreenBloc, LockScreenState>(
      listenWhen: (a, b) => b.error != null && a.error != b.error,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errorMessage(l10n, state.error!))),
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
            l10n.lockScreen.toUpperCase(),
            style: theme.textTheme.headlineSmall!.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
          backgroundColor: Colors.transparent,
        ),
        body: BlocBuilder<LockScreenBloc, LockScreenState>(
          builder: (context, state) {
            if (state.status == LockScreenStatus.loading) {
              return const Center(child: CircularProgressIndicator());
            }
            if (state.status == LockScreenStatus.unavailable) {
              return Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  l10n.lockScreenUnavailable,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              );
            }
            final pinSet = state.pin.isSet;
            final bloc = context.read<LockScreenBloc>();
            return SingleChildScrollView(
              child: Column(
                spacing: 8,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MechanixListTile(
                    contentPadding: tilePadding,
                    labelText: l10n.lockScreenPin,
                    trailingWidgets: [
                      if (state.busy)
                        const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      else
                        Text(
                          pinSet
                              ? l10n.lockScreenPinDigits(state.pin.digits)
                              : l10n.lockScreenPinOff,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      l10n.lockScreenPinHint,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  MechanixListTile(
                    key: const ValueKey('set_pin_tile'),
                    contentPadding: tilePadding,
                    labelText: pinSet
                        ? l10n.lockScreenChangePin
                        : l10n.lockScreenSetPin,
                    onTap: state.busy ? null : () => _setPin(context),
                  ),
                  if (pinSet) ...[
                    MechanixListTile(
                      key: const ValueKey('remove_pin_tile'),
                      contentPadding: tilePadding,
                      labelText: l10n.lockScreenRemovePin,
                      onTap: state.busy
                          ? null
                          : () => bloc.add(const PinRemoveRequested()),
                    ),
                    MechanixListTile(
                      contentPadding: tilePadding,
                      labelText: l10n.lockScreenAutoSubmit,
                      trailingWidgets: [
                        MechanixSwitch(
                          value: state.autoSubmit,
                          onChanged: (v) => bloc.add(AutoSubmitToggled(v)),
                        ),
                      ],
                      onTap: () =>
                          bloc.add(AutoSubmitToggled(!state.autoSubmit)),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
