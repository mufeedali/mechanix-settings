import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/constants/icons.dart';
import 'package:mechanix_settings/core/widgets/selection_sheet.dart';
import 'package:mechanix_settings/features/updates/blocs/updates_bloc.dart';
import 'package:mechanix_settings/features/updates/data/update_service.dart';
import 'package:mechanix_settings/features/updates/data/updates.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:widgets/widgets.dart';

const _tilePadding = EdgeInsets.symmetric(vertical: 18, horizontal: 24);

class UpdatesScreen extends StatelessWidget {
  const UpdatesScreen({super.key});

  /// One line on where things stand.
  static String status(AppLocalizations l10n, Updates u) {
    if (u.state == 'checking') return l10n.updatesChecking;
    if (u.state == 'updating') {
      return switch (u.phase) {
        'importing' || 'staging' => l10n.updatesInstalling,
        _ => l10n.updatesDownloading,
      };
    }
    if (u.state == 'rolling-back') return l10n.updatesRollingBack;
    if (u.rollbackQueued) return l10n.updatesRollbackReady(u.rollbackVersion);
    if (u.stagedVersion.isNotEmpty) return l10n.updatesReady(u.stagedVersion);
    if (u.updateAvailable) {
      return u.availableVersion.isEmpty
          ? l10n.updatesAvailable
          : l10n.updatesAvailableVersion(u.availableVersion);
    }
    if (u.lastChecked == null) return l10n.updatesNotChecked;
    return l10n.updatesUpToDate;
  }

  void _pickChannel(BuildContext context, Updates u) {
    final l10n = AppLocalizations.of(context)!;
    final bloc = context.read<UpdatesBloc>();
    MechanixBottomSheet.showModal<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SelectionSheet(
        title: l10n.updatesChannel,
        message: l10n.updatesChannelHint,
        options: [
          for (final (tag, name) in u.channels)
            SelectionOption(
              key: ValueKey('channel_$tag'),
              label: name,
              isSelected: tag == u.channel,
              onSelect: () {
                bloc.add(UpdatesChannelSelected(tag));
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
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return BlocListener<UpdatesBloc, UpdatesState>(
      listenWhen: (a, b) => b.error != null && a.error != b.error,
      listener: (context, state) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(switch (state.error!) {
            UpdateError.notAuthorized => l10n.updatesNotAuthorized,
            UpdateError.busy => l10n.updatesBusy,
            UpdateError.failed =>
              state.errorMessage.isEmpty
                  ? l10n.updatesFailed
                  : state.errorMessage,
          }),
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
            l10n.updates.toUpperCase(),
            style: theme.textTheme.headlineSmall!.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
          backgroundColor: Colors.transparent,
        ),
        body: BlocBuilder<UpdatesBloc, UpdatesState>(
          builder: (context, state) {
            final u = state.updates;
            if (u == null) {
              return const Center(child: CircularProgressIndicator());
            }
            final bloc = context.read<UpdatesBloc>();
            final channelName = u.channels
                .where((c) => c.$1 == u.channel)
                .map((c) => c.$2)
                .firstOrNull;
            return SingleChildScrollView(
              child: Column(
                spacing: 8,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MechanixListTile(
                    contentPadding: _tilePadding,
                    labelText: l10n.updatesVersion,
                    trailingWidgets: [
                      Text(u.bootedVersion, style: theme.textTheme.titleMedium),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      status(l10n, u),
                      key: const ValueKey('updates_status'),
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  if (u.state == 'updating')
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: LinearProgressIndicator(value: u.progress),
                    ),
                  if (u.canCancel)
                    MechanixListTile(
                      key: const ValueKey('updates_cancel'),
                      contentPadding: _tilePadding,
                      labelText: l10n.updatesCancel,
                      onTap: () => bloc.add(const UpdatesCancelRequested()),
                    ),
                  if (u.restartPending)
                    MechanixListTile(
                      key: const ValueKey('updates_restart'),
                      contentPadding: _tilePadding,
                      labelText: l10n.updatesRestart,
                      onTap: () => bloc.add(const UpdatesRestartRequested()),
                    )
                  else if (u.updateAvailable)
                    MechanixListTile(
                      key: const ValueKey('updates_install'),
                      contentPadding: _tilePadding,
                      labelText: l10n.updatesInstall,
                      enabled: !u.busy,
                      onTap: u.busy
                          ? null
                          : () => bloc.add(const UpdatesInstallRequested()),
                    ),
                  MechanixListTile(
                    key: const ValueKey('updates_check'),
                    contentPadding: _tilePadding,
                    labelText: l10n.updatesCheck,
                    enabled: !u.busy,
                    onTap: u.busy
                        ? null
                        : () => bloc.add(const UpdatesCheckRequested()),
                  ),
                  if (u.channels.length > 1)
                    MechanixListTile(
                      key: const ValueKey('updates_channel'),
                      contentPadding: _tilePadding,
                      labelText: l10n.updatesChannel,
                      enabled: !u.busy,
                      onTap: u.busy ? null : () => _pickChannel(context, u),
                      trailingWidgets: [
                        Text(
                          channelName ?? u.channel,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  if (u.rollbackVersion.isNotEmpty && !u.rollbackQueued)
                    MechanixListTile(
                      key: const ValueKey('updates_rollback'),
                      contentPadding: _tilePadding,
                      labelText: l10n.updatesRollback(u.rollbackVersion),
                      enabled: !u.busy,
                      onTap: u.busy
                          ? null
                          : () => bloc.add(const UpdatesRollbackRequested()),
                    ),
                  if (u.lastError.isNotEmpty && !u.busy)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(
                        u.lastError,
                        style: muted?.copyWith(color: theme.colorScheme.error),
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
