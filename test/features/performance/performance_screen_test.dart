import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/features/performance/blocs/performance_bloc.dart';
import 'package:mechanix_settings/features/performance/blocs/performance_event.dart';
import 'package:mechanix_settings/features/performance/blocs/performance_state.dart';
import 'package:mechanix_settings/features/performance/data/models/performance.dart';
import 'package:mechanix_settings/features/performance/presentation/screens/performance_screen.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class MockPerformanceBloc extends MockBloc<PerformanceEvent, PerformanceState>
    implements PerformanceBloc {}

void main() {
  late MockPerformanceBloc bloc;
  late AppLocalizations l10n;

  const gpu = GpuPerformance(
    level: Choice(available: ['auto', 'manual'], current: 'auto'),
    manualClock: 500,
    manualClockMin: 220,
    manualClockMax: 680,
  );
  const device = Performance(
    profile: Choice(available: ['Eco', 'Balanced'], current: 'Balanced'),
    cpuGovernor: Choice(available: ['schedutil'], current: 'schedutil'),
    gpu: gpu,
  );

  setUp(() => bloc = MockPerformanceBloc());

  Future<void> pump(WidgetTester tester, Performance p) async {
    when(
      () => bloc.state,
    ).thenReturn(PerformanceState(loaded: true, performance: p));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BlocProvider<PerformanceBloc>.value(
          value: bloc,
          child: const PerformanceScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    l10n = AppLocalizations.of(tester.element(find.byType(PerformanceScreen)))!;
  }

  testWidgets('shows the device\'s profiles and only what it has', (
    tester,
  ) async {
    await pump(tester, device);
    expect(find.text('Eco'), findsOneWidget);
    expect(find.text('Balanced'), findsOneWidget);
    expect(find.text(l10n.performanceCpuGovernor), findsOneWidget);
    expect(find.text(l10n.performanceCpuScheduler), findsNothing);
    expect(find.byKey(const ValueKey('performance_gpu_clock')), findsNothing);

    await tester.tap(find.text('Eco'));
    verify(() => bloc.add(const ProfileSelected('Eco'))).called(1);
    await tester.tap(find.byKey(const ValueKey('performance_gpu_manual')));
    verify(() => bloc.add(const GpuManualToggled(true))).called(1);
  });

  testWidgets('a manual GPU shows its clock', (tester) async {
    await pump(
      tester,
      device.copyWith(
        gpu: gpu.copyWith(level: gpu.level.withCurrent('manual')),
      ),
    );
    expect(find.byKey(const ValueKey('performance_gpu_clock')), findsOneWidget);
    expect(find.text(l10n.performanceMhz(500)), findsOneWidget);
  });

  testWidgets('the governor is picked in a sheet', (tester) async {
    await pump(tester, device);
    await tester.tap(find.byKey(const ValueKey('performance_cpu_governor')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('choice_schedutil')));
    await tester.pumpAndSettle();
    verify(() => bloc.add(const CpuGovernorSelected('schedutil'))).called(1);
  });
}
