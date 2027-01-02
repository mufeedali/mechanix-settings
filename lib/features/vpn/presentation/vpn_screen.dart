import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/constants/icons.dart';
import 'package:mechanix_settings/features/vpn/blocs/vpn_bloc.dart';
import 'package:mechanix_settings/features/vpn/data/vpn.dart';
import 'package:mechanix_settings/features/vpn/data/vpn_service.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:widgets/widgets.dart';

const _tilePadding = EdgeInsets.symmetric(vertical: 18, horizontal: 24);

class VpnScreen extends StatelessWidget {
  const VpnScreen({super.key});

  static String? status(AppLocalizations l10n, VpnProfile p) =>
      switch (p.state) {
        VpnState.connecting => l10n.vpnConnecting,
        VpnState.connected => l10n.vpnConnected,
        VpnState.disconnecting => l10n.vpnDisconnecting,
        VpnState.off => null,
      };

  static String notice(AppLocalizations l10n, VpnBlocState s) =>
      switch (s.error) {
        null => l10n.vpnImported(s.imported),
        VpnError.notAuthorized => l10n.vpnNotAuthorized,
        VpnError.invalidFile =>
          s.errorLine == null
              ? l10n.vpnInvalidFile
              : l10n.vpnInvalidFileLine(s.errorLine!),
        VpnError.failed =>
          s.errorMessage.isEmpty ? l10n.vpnFailed : s.errorMessage,
      };

  Future<void> _confirmRemove(BuildContext context, VpnProfile p) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final bloc = context.read<VpnBloc>();
    return MechanixBottomSheet.showModal<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => Padding(
        padding: const EdgeInsets.only(
          left: 24,
          right: 24,
          top: 12,
          bottom: 32,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.vpnRemovePrompt(p.name),
              style: theme.textTheme.headlineSmall?.copyWith(
                color: theme.colorScheme.onPrimary,
              ),
            ),
            const SizedBox(height: 24),
            Row(
              spacing: 12,
              children: [
                Expanded(
                  child: MechanixButton.outline(
                    key: const ValueKey('vpn_remove_cancel'),
                    size: ButtonSize.large,
                    icon: ImageIcon(
                      const AssetImage(SettingIcons.cancel),
                      size: 32,
                      color: theme.colorScheme.onSurface,
                    ),
                    label: l10n.close.toUpperCase(),
                    onPressed: () => Navigator.pop(sheet),
                  ),
                ),
                Expanded(
                  child: MechanixButton(
                    key: const ValueKey('vpn_remove_confirm'),
                    size: ButtonSize.large,
                    icon: ImageIcon(
                      const AssetImage(SettingIcons.delete),
                      color: theme.colorScheme.error,
                      size: 32,
                    ),
                    label: l10n.vpnRemove.toUpperCase(),
                    backgroundColor: theme.colorScheme.surfaceContainerHigh,
                    foregroundColor: theme.colorScheme.error,
                    onPressed: () {
                      Navigator.pop(sheet);
                      bloc.add(VpnRemoveRequested(p));
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return BlocListener<VpnBloc, VpnBlocState>(
      listenWhen: (a, b) => b.notice != a.notice,
      listener: (context, state) => ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(notice(l10n, state)))),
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
            l10n.vpn.toUpperCase(),
            style: theme.textTheme.headlineSmall!.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
          backgroundColor: Colors.transparent,
        ),
        body: BlocBuilder<VpnBloc, VpnBlocState>(
          builder: (context, state) {
            if (!state.loaded) {
              return const Center(child: CircularProgressIndicator());
            }
            final profiles = state.profiles;
            if (profiles == null) {
              return Padding(
                padding: const EdgeInsets.all(24),
                child: Text(l10n.vpnUnavailable, style: muted),
              );
            }
            final bloc = context.read<VpnBloc>();
            return SingleChildScrollView(
              child: Column(
                spacing: 8,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final p in profiles)
                    MechanixListTile(
                      key: ValueKey('vpn_${p.path}'),
                      contentPadding: _tilePadding,
                      labelText: p.name,
                      supportingText: status(l10n, p),
                      onTap: () => bloc.add(VpnToggled(p, !p.on)),
                      trailingWidgets: [
                        MechanixIconButton.standard(
                          key: ValueKey('vpn_remove_${p.path}'),
                          size: IconButtonSize.small,
                          icon: ImageIcon(
                            const AssetImage(SettingIcons.delete),
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          onPressed: () => _confirmRemove(context, p),
                        ),
                        MechanixSwitch(
                          key: ValueKey('vpn_switch_${p.path}'),
                          value: p.on,
                          onChanged: (on) => bloc.add(VpnToggled(p, on)),
                        ),
                      ],
                    ),
                  if (profiles.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 8,
                      ),
                      child: Text(l10n.vpnEmpty, style: muted),
                    ),
                  MechanixListTile(
                    key: const ValueKey('vpn_import'),
                    contentPadding: _tilePadding,
                    labelText: l10n.vpnImport,
                    leadingWidgets: [
                      ImageIcon(
                        const AssetImage(SettingIcons.add),
                        color: theme.colorScheme.onSurface,
                      ),
                    ],
                    onTap: () => bloc.add(
                      VpnImportRequested(
                        title: l10n.vpnImport,
                        acceptLabel: l10n.vpnImportAccept,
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
