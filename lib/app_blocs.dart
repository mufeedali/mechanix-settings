import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/features/about/blocs/about_bloc.dart';
import 'package:mechanix_settings/features/about/blocs/about_event.dart';
import 'package:mechanix_settings/features/about/data/repositories/about_repository.dart';
import 'package:mechanix_settings/features/battery/blocs/battery_bloc.dart';
import 'package:mechanix_settings/features/battery/blocs/battery_event.dart';
import 'package:mechanix_settings/features/battery/data/repositories/battery_repository.dart';
import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_bloc.dart';
import 'package:mechanix_settings/features/bluetooth/data/repositories/bluetooth_repository.dart';
import 'package:mechanix_settings/features/date_time/blocs/date_time_bloc.dart';
import 'package:mechanix_settings/features/date_time/blocs/date_time_event.dart';
import 'package:mechanix_settings/features/date_time/data/repositories/date_time_repository.dart';
import 'package:mechanix_settings/features/display/blocs/display_bloc.dart';
import 'package:mechanix_settings/features/display/blocs/display_event.dart';
import 'package:mechanix_settings/features/display/data/repositories/display_repository.dart';
import 'package:mechanix_settings/features/language/blocs/language_bloc.dart';
import 'package:mechanix_settings/features/language/blocs/language_event.dart';
import 'package:mechanix_settings/features/language/data/repositories/language_repository.dart';
import 'package:mechanix_settings/features/lighting/blocs/lighting_bloc.dart';
import 'package:mechanix_settings/features/lighting/blocs/lighting_event.dart';
import 'package:mechanix_settings/features/lighting/data/repositories/lighting_repository.dart';
import 'package:mechanix_settings/features/lock_screen/blocs/lock_screen_bloc.dart';
import 'package:mechanix_settings/features/lock_screen/blocs/lock_screen_event.dart';
import 'package:mechanix_settings/features/lock_screen/data/repositories/lock_screen_repository.dart';
import 'package:mechanix_settings/features/controller/blocs/controller_bloc.dart';
import 'package:mechanix_settings/features/controller/data/repositories/controller_repository.dart';
import 'package:mechanix_settings/features/developer/blocs/developer_bloc.dart';
import 'package:mechanix_settings/features/developer/data/repositories/developer_repository.dart';
import 'package:mechanix_settings/features/sleep/blocs/sleep_bloc.dart';
import 'package:mechanix_settings/features/sleep/data/sleep_repository.dart';
import 'package:mechanix_settings/features/updates/blocs/updates_bloc.dart';
import 'package:mechanix_settings/features/updates/data/updates_repository.dart';
import 'package:mechanix_settings/features/vpn/blocs/vpn_bloc.dart';
import 'package:mechanix_settings/features/vpn/data/vpn_repository.dart';
import 'package:mechanix_settings/features/performance/blocs/performance_bloc.dart';
import 'package:mechanix_settings/features/performance/blocs/performance_event.dart';
import 'package:mechanix_settings/features/performance/data/repositories/performance_repository.dart';
import 'package:mechanix_settings/features/sound/blocs/sound_bloc.dart';
import 'package:mechanix_settings/features/sound/blocs/sound_event.dart';
import 'package:mechanix_settings/features/sound/data/repositories/sound_repository.dart';
import 'package:mechanix_settings/features/wireless/blocs/wireless_bloc.dart';
import 'package:mechanix_settings/features/wireless/data/repositories/wireless_repository.dart';

/// Every settings feature's bloc, started with its first events, for the
/// screens under [child]. Needs the repositories of `AppRepositories` above it.
class AppBlocs extends StatelessWidget {
  const AppBlocs({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<WirelessBloc>(
          lazy: false,
          create: (context) => WirelessBloc(
            wirelessRepository: context.read<WirelessRepository>(),
          )..add(InitWifi()),
        ),
        BlocProvider<BluetoothBloc>(
          lazy: false,
          create: (context) =>
              BluetoothBloc(context.read<BluetoothRepository>())
                ..add(const LoadBluetooth()),
        ),
        BlocProvider<DateTimeBloc>(
          create: (context) =>
              DateTimeBloc(context.read<DateTimeRepository>())
                ..add(const InitializeDateTimeEvent()),
        ),
        BlocProvider<BatteryBloc>(
          create: (context) =>
              BatteryBloc(batteryRepository: context.read<BatteryRepository>())
                ..add(const BatteryInit())
                ..add(const BatteryInfoRequested()),
        ),
        BlocProvider<AboutBloc>(
          create: (context) =>
              AboutBloc(context.read<AboutRepository>())
                ..add(const LoadAboutDetails()),
        ),
        BlocProvider<SoundBloc>(
          lazy: false,
          create: (context) =>
              SoundBloc(soundRepository: context.read<SoundRepository>())
                ..add(const SoundInit())
                ..add(const LoadSoundSettings()),
        ),
        BlocProvider<LanguageBloc>(
          create: (context) =>
              LanguageBloc(context.read<LanguageRepository>())
                ..add(const InitializeLanguage()),
        ),
        BlocProvider<DisplayBloc>(
          create: (context) => DisplayBloc(context.read<DisplayRepository>())
            ..add(const DisplayInit())
            ..add(const LoadDisplaySettings()),
        ),
        // Not lazy: the settings menu shows Lighting only once it knows there are lights.
        BlocProvider<LightingBloc>(
          lazy: false,
          create: (context) =>
              LightingBloc(context.read<LightingRepository>())
                ..add(const LightingStarted()),
        ),
        // Not lazy: the settings menu shows Performance only on a device that has it.
        BlocProvider<PerformanceBloc>(
          lazy: false,
          create: (context) =>
              PerformanceBloc(context.read<PerformanceRepository>())
                ..add(const PerformanceStarted()),
        ),
        // Not lazy: the settings menu shows Controller only on a device that has one.
        BlocProvider<ControllerBloc>(
          lazy: false,
          create: (context) =>
              ControllerBloc(context.read<ControllerRepository>())
                ..add(const ControllerStarted()),
        ),
        BlocProvider<DeveloperBloc>(
          create: (context) =>
              DeveloperBloc(context.read<DeveloperRepository>())
                ..add(const DeveloperStarted()),
        ),
        BlocProvider<SleepBloc>(
          create: (context) =>
              SleepBloc(context.read<SleepRepository>())
                ..add(const SleepStarted()),
        ),
        // Not lazy: the settings menu shows Updates only where there is an update service.
        BlocProvider<UpdatesBloc>(
          lazy: false,
          create: (context) =>
              UpdatesBloc(context.read<UpdatesRepository>())
                ..add(const UpdatesStarted()),
        ),
        BlocProvider<VpnBloc>(
          create: (context) =>
              VpnBloc(context.read<VpnRepository>())..add(const VpnStarted()),
        ),
        BlocProvider<LockScreenBloc>(
          create: (context) =>
              LockScreenBloc(context.read<LockScreenRepository>())
                ..add(const LockScreenStarted()),
        ),
      ],
      child: child,
    );
  }
}
