import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:nousdeux/core/utils/provider_retry.dart';
import 'package:nousdeux/core/config/app_config.dart';
import 'package:nousdeux/core/constants/app_strings.dart';
import 'package:nousdeux/core/l10n/app_languages.dart';
import 'package:nousdeux/core/services/crash_reporting.dart';
import 'package:nousdeux/core/services/fcm_service.dart';
import 'package:nousdeux/core/services/local_notifications.dart';
import 'package:nousdeux/core/services/local_time_zone.dart';
import 'package:nousdeux/core/services/pill_reminders.dart';
import 'package:nousdeux/core/utils/app_router.dart';
import 'package:nousdeux/presentation/providers/auth_provider.dart';
import 'package:nousdeux/presentation/providers/locale_provider.dart';
import 'package:nousdeux/presentation/screens/update/update_gate.dart';
import 'package:nousdeux/presentation/theme/app_theme.dart';

void main() => runWithCrashReporting(_start);

Future<void> _start() async {
  WidgetsFlutterBinding.ensureInitialized();

  // The bundled font's licence, shown on the licences page.
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'Manrope',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });

  for (final locale in AppLanguages.dateLocales) {
    await initializeDateFormatting(locale, null);
  }

  if (AppConfig.isSupabaseConfigured) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      anonKey: AppConfig.supabaseAnonKey,
    );
  }

  try {
    await Firebase.initializeApp();
  } catch (_) {
    // Firebase not configured (e.g. missing google-services.json); app works without push.
  }

  try {
    // Reminders are planned in the phone's zone, even without the plugin.
    await initLocalTimeZone();
  } catch (_) {}
  LocalNotifications notifications = const NoLocalNotifications();
  try {
    notifications = await PluginLocalNotifications.start(
      categories: pillDarwinCategories(),
      backgroundHandler: pillNotificationBackgroundHandler,
    );
  } catch (_) {
    // Local notifications may not be available.
  }

  runApp(
    ProviderScope(
      retry: noProviderRetry,
      overrides: [localNotificationsProvider.overrideWithValue(notifications)],
      child: const MainApp(),
    ),
  );
}

class MainApp extends ConsumerWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = AppTheme.dark;
    final locale = ref.watch(appLocaleProvider);
    final supportedLocales = AppLanguages.locales;
    const localizationsDelegates = [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ];
    if (!AppConfig.isSupabaseConfigured) {
      return MaterialApp(
        title: 'Nous Deux',
        debugShowCheckedModeBanner: false,
        theme: theme,
        darkTheme: theme,
        locale: locale,
        supportedLocales: supportedLocales,
        localizationsDelegates: localizationsDelegates,
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Text(
                appSupabaseConfigMessage(locale.languageCode),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      );
    }
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: 'Nous Deux',
      debugShowCheckedModeBanner: false,
      theme: theme,
      darkTheme: theme,
      locale: locale,
      supportedLocales: supportedLocales,
      localizationsDelegates: localizationsDelegates,
      routerConfig: router,
      // The update screen sits over every page (docs/UPDATE_SCREEN.md).
      builder: (context, child) =>
          _FcmRegistration(child: UpdateGate(child: child)),
    );
  }
}

/// Registers FCM token with profile when user is signed in (once per session).
class _FcmRegistration extends ConsumerStatefulWidget {
  const _FcmRegistration({this.child});
  final Widget? child;

  @override
  ConsumerState<_FcmRegistration> createState() => _FcmRegistrationState();
}

class _FcmRegistrationState extends ConsumerState<_FcmRegistration> {
  bool _registered = false;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider).value;
    if (user == null) {
      _registered = false;
    } else if (!_registered) {
      _registered = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        registerFcmToken(ref);
      });
    }
    return widget.child ?? const SizedBox.shrink();
  }
}
