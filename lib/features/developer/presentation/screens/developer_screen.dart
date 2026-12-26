import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/constants/icons.dart';
import 'package:mechanix_settings/core/widgets/selection_sheet.dart';
import 'package:mechanix_settings/features/developer/blocs/developer_bloc.dart';
import 'package:mechanix_settings/features/developer/data/repositories/developer_repository.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:widgets/widgets.dart';

const _tilePadding = EdgeInsets.symmetric(vertical: 18, horizontal: 24);

class DeveloperScreen extends StatelessWidget {
  const DeveloperScreen({super.key});

  /// usb_moded's mode names, as words; an unknown one as itself.
  static String usbModeName(AppLocalizations l10n, String mode) =>
      switch (mode) {
        'developer_mode' => l10n.developerUsbNetwork,
        'tethering_mode' => l10n.developerUsbTethering,
        'mtp_mode' || 'mtp_ffs_mode' => l10n.developerUsbFiles,
        'charging_only' => l10n.developerUsbCharging,
        'host_mode' => l10n.developerUsbHost,
        _ => mode,
      };

  void _pickUsbMode(BuildContext context, DeveloperState state) {
    final l10n = AppLocalizations.of(context)!;
    final bloc = context.read<DeveloperBloc>();
    MechanixBottomSheet.showModal<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SelectionSheet(
        title: l10n.developerUsbMode,
        message: l10n.developerUsbModeHint,
        options: [
          for (final mode in state.usbModes!)
            SelectionOption(
              key: ValueKey('usb_mode_$mode'),
              label: usbModeName(l10n, mode),
              isSelected: mode == state.usbMode,
              onSelect: () {
                bloc.add(UsbModeSelected(mode));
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

    return BlocListener<DeveloperBloc, DeveloperState>(
      listenWhen: (a, b) => b.error != null && a.error != b.error,
      listener: (context, state) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            state.error == DeveloperError.notAuthorized
                ? l10n.developerNotAuthorized
                : l10n.developerSetFailed,
          ),
        ),
      ),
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
            l10n.developer.toUpperCase(),
            style: theme.textTheme.headlineSmall!.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
          backgroundColor: Colors.transparent,
        ),
        body: BlocBuilder<DeveloperBloc, DeveloperState>(
          builder: (context, state) {
            if (!state.loaded) {
              return const Center(child: CircularProgressIndicator());
            }
            final bloc = context.read<DeveloperBloc>();
            return SingleChildScrollView(
              child: Column(
                spacing: 8,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (state.usbModes != null)
                    MechanixListTile(
                      key: const ValueKey('developer_usb_mode'),
                      contentPadding: _tilePadding,
                      labelText: l10n.developerUsbMode,
                      onTap: () => _pickUsbMode(context, state),
                      trailingWidgets: [
                        Text(
                          state.usbMode == null
                              ? ''
                              : usbModeName(l10n, state.usbMode!),
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  if (state.sshAvailable)
                    MechanixListTile(
                      contentPadding: _tilePadding,
                      labelText: l10n.developerSsh,
                      onTap: state.sshBusy
                          ? null
                          : () => bloc.add(SshToggled(!state.sshEnabled)),
                      trailingWidgets: [
                        MechanixSwitch(
                          key: const ValueKey('developer_ssh'),
                          value: state.sshEnabled,
                          onChanged: state.sshBusy
                              ? null
                              : (v) => bloc.add(SshToggled(v)),
                        ),
                      ],
                    ),
                  if (state.sshAvailable)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(
                        l10n.developerSshHint,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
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
