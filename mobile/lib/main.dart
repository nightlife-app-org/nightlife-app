import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import 'core/api/api_client.dart';
import 'core/auth/auth_controller.dart';
import 'core/config.dart';
import 'core/theme/app_theme.dart';
import 'router.dart';

Future<void> main() async {
  // Fonts ship in assets/google_fonts, so never fetch them at runtime.
  GoogleFonts.config.allowRuntimeFetching = false;
  final app = ProviderScope(
    overrides: [
      // When a token refresh fails, drop the app to signed-out.
      sessionExpiredProvider.overrideWith(
        (ref) =>
            () => ref.read(authControllerProvider.notifier).sessionExpired(),
      ),
    ],
    child: const NightlifeApp(),
  );

  // Error tracking is opt-in per build: --dart-define=SENTRY_DSN=...
  if (AppConfig.sentryDsn.isEmpty) {
    runApp(app);
    return;
  }
  await SentryFlutter.init((options) {
    options
      ..dsn = AppConfig.sentryDsn
      ..environment = AppConfig.environment
      ..tracesSampleRate = 0.2
      // No IPs, cookies or request bodies leave the device.
      ..sendDefaultPii = false;
  }, appRunner: () => runApp(SentryWidget(child: app)));
}

class NightlifeApp extends ConsumerWidget {
  const NightlifeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    title: 'Nightlife',
    debugShowCheckedModeBanner: false,
    theme: buildDarkTheme(),
    darkTheme: buildDarkTheme(),
    themeMode: ThemeMode.dark,
    routerConfig: ref.watch(routerProvider),
    // The demo is a phone app shown in a browser: keep it phone-width.
    builder: AppConfig.demoMode
        ? (context, child) => ColoredBox(
            color: const Color(0xFF050508),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: child,
              ),
            ),
          )
        : null,
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    supportedLocales: const [Locale('es'), Locale('en')],
  );
}
