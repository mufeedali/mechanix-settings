import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/features/lock_screen/blocs/lock_screen_bloc.dart';
import 'package:mechanix_settings/features/lock_screen/blocs/lock_screen_event.dart';
import 'package:mechanix_settings/features/lock_screen/blocs/lock_screen_state.dart';
import 'package:mechanix_settings/features/lock_screen/data/models/pin_status.dart';
import 'package:mechanix_settings/features/lock_screen/presentation/screens/lock_screen_screen.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class MockLockScreenBloc extends MockBloc<LockScreenEvent, LockScreenState>
    implements LockScreenBloc {}

void main() {
  late MockLockScreenBloc bloc;
  late AppLocalizations l10n;

  setUpAll(() => registerFallbackValue(const LockScreenStarted()));
  setUp(() => bloc = MockLockScreenBloc());

  Future<void> pump(WidgetTester tester, LockScreenState state) async {
    when(() => bloc.state).thenReturn(state);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BlocProvider<LockScreenBloc>.value(
          value: bloc,
          child: const LockScreenScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    l10n = AppLocalizations.of(tester.element(find.byType(LockScreenScreen)))!;
  }

  const ready = LockScreenState(status: LockScreenStatus.ready);

  testWidgets('without a PIN offers to set one', (tester) async {
    await pump(tester, ready);
    expect(find.text(l10n.lockScreenPinOff), findsOneWidget);
    expect(find.text(l10n.lockScreenSetPin), findsOneWidget);
    expect(find.text(l10n.lockScreenRemovePin), findsNothing);
    expect(find.text(l10n.lockScreenAutoSubmit), findsNothing);
  });

  testWidgets('with a PIN offers change, remove and auto-submit', (
    tester,
  ) async {
    await pump(tester, ready.copyWith(pin: const PinStatus(digits: 6)));
    expect(find.text(l10n.lockScreenPinDigits(6)), findsOneWidget);
    expect(find.text(l10n.lockScreenChangePin), findsOneWidget);
    await tester.tap(find.text(l10n.lockScreenRemovePin));
    verify(() => bloc.add(const PinRemoveRequested())).called(1);
    expect(find.text(l10n.lockScreenAutoSubmit), findsOneWidget);
  });

  testWidgets('says when the PIN service is missing', (tester) async {
    await pump(
      tester,
      const LockScreenState(status: LockScreenStatus.unavailable),
    );
    expect(find.text(l10n.lockScreenUnavailable), findsOneWidget);
  });

  testWidgets('a PIN is entered twice, then set', (tester) async {
    await pump(tester, ready);
    await tester.tap(find.text(l10n.lockScreenSetPin));
    await tester.pumpAndSettle();
    expect(find.text(l10n.lockScreenEnterPin), findsOneWidget);

    await tester.enterText(find.byType(TextField), '2468');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('pin_next')));
    await tester.pumpAndSettle();
    expect(find.text(l10n.lockScreenConfirmPin), findsOneWidget);

    await tester.enterText(find.byType(TextField), '2468');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('pin_next')));
    await tester.pumpAndSettle();
    verify(() => bloc.add(const PinSetRequested('2468'))).called(1);
  });

  testWidgets('a mismatched confirmation starts over', (tester) async {
    await pump(tester, ready);
    await tester.tap(find.text(l10n.lockScreenSetPin));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '2468');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('pin_next')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '1357');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('pin_next')));
    await tester.pumpAndSettle();
    expect(find.text(l10n.lockScreenPinMismatch), findsOneWidget);
    expect(find.text(l10n.lockScreenEnterPin), findsOneWidget);
    verifyNever(() => bloc.add(any(that: isA<PinSetRequested>())));
  });
}
