import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/core/widgets/custom_toggle.dart';
import 'package:mechanix_settings/features/battery/blocs/battery_bloc.dart';
import 'package:mechanix_settings/features/battery/blocs/battery_event.dart';
import 'package:mechanix_settings/features/battery/blocs/battery_state.dart';
import 'package:mechanix_settings/features/battery/presentation/widgets/battery_saver_card.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class MockBatteryBloc extends MockBloc<BatteryEvent, BatteryState>
    implements BatteryBloc {}

void main() {
  late MockBatteryBloc bloc;

  setUp(() => bloc = MockBatteryBloc());

  Future<void> pump(WidgetTester tester, List<String> modes) async {
    when(
      () => bloc.state,
    ).thenReturn(BatteryState(availableBatteryModes: modes));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: BlocProvider<BatteryBloc>.value(
            value: bloc,
            child: const BatterySaverCard(),
          ),
        ),
      ),
    );
  }

  testWidgets('shows the saver toggle with a power-saver profile', (
    tester,
  ) async {
    await pump(tester, ['power-saver', 'balanced', 'performance']);
    expect(find.byType(CustomToggle), findsOneWidget);
  });

  testWidgets('hides it without a power profiles service', (tester) async {
    await pump(tester, []);
    expect(find.byType(CustomToggle), findsNothing);
  });

  testWidgets('hides it when no profile saves power', (tester) async {
    await pump(tester, ['balanced', 'performance']);
    expect(find.byType(CustomToggle), findsNothing);
  });
}
