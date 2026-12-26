import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/constants/icons.dart';
import 'package:mechanix_settings/core/widgets/selection_sheet.dart';
import 'package:mechanix_settings/features/performance/blocs/performance_bloc.dart';
import 'package:mechanix_settings/features/performance/blocs/performance_event.dart';
import 'package:mechanix_settings/features/performance/blocs/performance_state.dart';
import 'package:mechanix_settings/features/performance/data/models/performance.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:widgets/widgets.dart';

const _tilePadding = EdgeInsets.symmetric(vertical: 18, horizontal: 24);

class PerformanceScreen extends StatelessWidget {
  const PerformanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return BlocListener<PerformanceBloc, PerformanceState>(
      listenWhen: (a, b) => b.failed && !a.failed,
      listener: (context, _) => ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.performanceSetFailed))),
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
            l10n.performance.toUpperCase(),
            style: theme.textTheme.headlineSmall!.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          ),
          backgroundColor: Colors.transparent,
        ),
        body: BlocBuilder<PerformanceBloc, PerformanceState>(
          builder: (context, state) {
            final p = state.performance;
            final bloc = context.read<PerformanceBloc>();
            return SingleChildScrollView(
              child: Column(
                spacing: 8,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (p.profile case final profile?) ...[
                    _Heading(l10n.performanceProfile),
                    for (final value in profile.available)
                      MechanixListTile(
                        key: ValueKey('performance_profile_$value'),
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 12,
                        ),
                        onTap: () => bloc.add(ProfileSelected(value)),
                        leadingWidgets: [
                          MechanixRadio<String>(
                            value: value,
                            groupValue: profile.current,
                            onChanged: (_) => bloc.add(ProfileSelected(value)),
                          ),
                        ],
                        labelText: value,
                      ),
                  ],
                  if (p.cpuGovernor != null ||
                      p.cpuScheduler != null ||
                      p.gpu != null)
                    _Heading(l10n.performanceAdvanced),
                  if (p.cpuGovernor case final governor?)
                    _ChoiceTile(
                      key: const ValueKey('performance_cpu_governor'),
                      title: l10n.performanceCpuGovernor,
                      choice: governor,
                      onSelect: (v) => bloc.add(CpuGovernorSelected(v)),
                    ),
                  if (p.cpuScheduler case final scheduler?)
                    _ChoiceTile(
                      key: const ValueKey('performance_cpu_scheduler'),
                      title: l10n.performanceCpuScheduler,
                      choice: scheduler,
                      onSelect: (v) => bloc.add(CpuSchedulerSelected(v)),
                    ),
                  if (p.gpu case final gpu? when gpu.canBeManual) ...[
                    MechanixListTile(
                      contentPadding: _tilePadding,
                      labelText: l10n.performanceManualGpuClock,
                      onTap: () => bloc.add(GpuManualToggled(!gpu.isManual)),
                      trailingWidgets: [
                        MechanixSwitch(
                          key: const ValueKey('performance_gpu_manual'),
                          value: gpu.isManual,
                          onChanged: (v) => bloc.add(GpuManualToggled(v)),
                        ),
                      ],
                    ),
                    if (gpu.isManual) _GpuClockSlider(gpu: gpu),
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

class _Heading extends StatelessWidget {
  final String text;
  const _Heading(this.text);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
      child: Text(
        text.toUpperCase(),
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// A value from a list, picked in a sheet.
class _ChoiceTile extends StatelessWidget {
  final String title;
  final Choice choice;
  final ValueChanged<String> onSelect;

  const _ChoiceTile({
    super.key,
    required this.title,
    required this.choice,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    void open() => MechanixBottomSheet.showModal<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SelectionSheet(
        title: title,
        options: [
          for (final value in choice.available)
            SelectionOption(
              key: ValueKey('choice_$value'),
              label: value,
              isSelected: value == choice.current,
              onSelect: () {
                onSelect(value);
                Navigator.of(sheet).pop();
              },
            ),
        ],
      ),
    );
    return MechanixListTile(
      contentPadding: _tilePadding,
      labelText: title,
      onTap: open,
      trailingWidgets: [
        Text(
          choice.current,
          style: theme.textTheme.titleMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// The manual GPU clock; applied when the slider is let go.
class _GpuClockSlider extends StatefulWidget {
  final GpuPerformance gpu;
  const _GpuClockSlider({required this.gpu});

  @override
  State<_GpuClockSlider> createState() => _GpuClockSliderState();
}

class _GpuClockSliderState extends State<_GpuClockSlider> {
  double? _dragging;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final gpu = widget.gpu;
    final min = gpu.manualClockMin.toDouble();
    final max = gpu.manualClockMax.toDouble();
    final value = (_dragging ?? gpu.manualClock.toDouble()).clamp(min, max);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: MechanixSlider(
              key: const ValueKey('performance_gpu_clock'),
              value: value,
              min: min,
              max: max,
              size: MechanixSliderSize.medium,
              showValueLabel: false,
              onChanged: max > min
                  ? (v) => setState(() => _dragging = v)
                  : null,
              onChangeEnd: (v) {
                setState(() => _dragging = null);
                context.read<PerformanceBloc>().add(GpuClockChanged(v.round()));
              },
            ),
          ),
          SizedBox(
            width: 96,
            child: Text(
              l10n.performanceMhz(value.round()),
              textAlign: TextAlign.end,
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
