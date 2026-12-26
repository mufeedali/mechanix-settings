import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/constants/icons.dart';
import 'package:mechanix_settings/features/controller/blocs/controller_bloc.dart';
import 'package:mechanix_settings/generated/input.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:widgets/widgets.dart';

class ControllerScreen extends StatelessWidget {
  const ControllerScreen({super.key});

  static (String, String) labels(AppLocalizations l10n, GamepadTarget t) =>
      switch (t) {
        GamepadTarget.xboxSeries => (
          l10n.controllerXboxSeries,
          l10n.controllerXboxSeriesHint,
        ),
        GamepadTarget.xb360 => (l10n.controllerXb360, l10n.controllerXb360Hint),
        GamepadTarget.ds5 => (l10n.controllerDs5, l10n.controllerDs5Hint),
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return BlocListener<ControllerBloc, ControllerState>(
      listenWhen: (a, b) => b.failed && !a.failed,
      listener: (context, _) => ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.controllerSetFailed))),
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
            l10n.controller.toUpperCase(),
            style: theme.textTheme.headlineSmall!.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
          backgroundColor: Colors.transparent,
        ),
        body: BlocBuilder<ControllerBloc, ControllerState>(
          builder: (context, state) {
            final bloc = context.read<ControllerBloc>();
            return SingleChildScrollView(
              child: Column(
                spacing: 8,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                    child: Text(
                      l10n.controllerTypeHint,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  for (final target in GamepadTarget.values)
                    MechanixListTile(
                      key: ValueKey('controller_${target.value}'),
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 12,
                      ),
                      onTap: () => bloc.add(ControllerTargetSelected(target)),
                      leadingWidgets: [
                        MechanixRadio<GamepadTarget>(
                          value: target,
                          groupValue: state.target,
                          onChanged: (_) =>
                              bloc.add(ControllerTargetSelected(target)),
                        ),
                      ],
                      label: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            labels(l10n, target).$1,
                            style: theme.textTheme.titleLarge,
                          ),
                          Text(
                            labels(l10n, target).$2,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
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
