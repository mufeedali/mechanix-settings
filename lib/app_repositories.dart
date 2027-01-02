import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/features/about/data/repositories/about_repository.dart';
import 'package:mechanix_settings/features/about/data/repositories/about_repository_impl.dart';
import 'package:mechanix_settings/features/battery/data/repositories/battery_repository.dart';
import 'package:mechanix_settings/features/battery/data/repositories/battery_repository_impl.dart';
import 'package:mechanix_settings/features/bluetooth/data/repositories/bluetooth_repository.dart';
import 'package:mechanix_settings/features/bluetooth/data/repositories/bluetooth_repository_impl.dart';
import 'package:mechanix_settings/features/date_time/data/repositories/date_time_repository.dart';
import 'package:mechanix_settings/features/date_time/data/repositories/date_time_repository_impl.dart';
import 'package:mechanix_settings/features/display/data/repositories/display_repository.dart';
import 'package:mechanix_settings/features/display/data/repositories/display_repository_impl.dart';
import 'package:mechanix_settings/features/language/data/repositories/language_repository.dart';
import 'package:mechanix_settings/features/lighting/data/repositories/lighting_repository.dart';
import 'package:mechanix_settings/features/lighting/data/repositories/lighting_repository_impl.dart';
import 'package:mechanix_settings/features/lock_screen/data/repositories/lock_screen_repository.dart';
import 'package:mechanix_settings/features/lock_screen/data/repositories/lock_screen_repository_impl.dart';
import 'package:mechanix_settings/features/controller/data/repositories/controller_repository.dart';
import 'package:mechanix_settings/features/controller/data/repositories/controller_repository_impl.dart';
import 'package:mechanix_settings/features/developer/data/repositories/developer_repository.dart';
import 'package:mechanix_settings/features/sleep/data/sleep_repository.dart';
import 'package:mechanix_settings/features/updates/data/updates_repository.dart';
import 'package:mechanix_settings/features/vpn/data/vpn_repository.dart';
import 'package:mechanix_settings/features/performance/data/repositories/performance_repository.dart';
import 'package:mechanix_settings/features/performance/data/repositories/performance_repository_impl.dart';
import 'package:mechanix_settings/features/language/data/repositories/language_repository_impl.dart';
import 'package:mechanix_settings/features/sound/data/repositories/sound_repository.dart';
import 'package:mechanix_settings/features/sound/data/repositories/sound_repository_impl.dart';
import 'package:mechanix_settings/features/wireless/data/repositories/wireless_repository.dart';
import 'package:mechanix_settings/features/wireless/data/repositories/wireless_repository_impl.dart';

/// Every feature's repository, for the blocs and screens under [child].
class AppRepositories extends StatelessWidget {
  const AppRepositories({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<WirelessRepository>(
          create: (_) => WirelessRepositoryImpl(),
        ),
        RepositoryProvider<BluetoothRepository>(
          create: (_) => BluetoothRepositoryImpl(),
        ),
        RepositoryProvider<DateTimeRepository>(
          create: (_) => DateTimeRepositoryImpl(),
        ),
        RepositoryProvider<BatteryRepository>(
          create: (_) => BatteryRepositoryImpl(),
        ),
        RepositoryProvider<AboutRepository>(
          create: (_) => AboutRepositoryImpl(),
        ),
        RepositoryProvider<SoundRepository>(
          create: (_) => SoundRepositoryImpl(),
        ),
        RepositoryProvider<LanguageRepository>(
          create: (_) => LanguageRepositoryImpl(),
        ),
        RepositoryProvider<DisplayRepository>(
          create: (_) => DisplayRepositoryImpl(),
        ),
        RepositoryProvider<LightingRepository>(
          create: (_) => LightingRepositoryImpl(),
        ),
        RepositoryProvider<LockScreenRepository>(
          create: (_) => LockScreenRepositoryImpl(),
        ),
        RepositoryProvider<PerformanceRepository>(
          create: (_) => PerformanceRepositoryImpl(),
        ),
        RepositoryProvider<ControllerRepository>(
          create: (_) => ControllerRepositoryImpl(),
        ),
        RepositoryProvider<DeveloperRepository>(
          create: (_) => DeveloperRepositoryImpl(),
        ),
        RepositoryProvider<SleepRepository>(
          create: (_) => SleepRepositoryImpl(),
        ),
        RepositoryProvider<UpdatesRepository>(
          create: (_) => UpdatesRepositoryImpl(),
        ),
        RepositoryProvider<VpnRepository>(
          create: (_) => VpnRepositoryImpl(),
          dispose: (r) => r.close(),
        ),
      ],
      child: child,
    );
  }
}
