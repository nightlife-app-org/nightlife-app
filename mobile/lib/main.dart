import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/api/api_client.dart';
import 'core/auth/auth_controller.dart';
import 'core/theme/app_theme.dart';
import 'router.dart';

void main() {
  runApp(
    ProviderScope(
      overrides: [
        // When a token refresh fails, drop the app to signed-out.
        sessionExpiredProvider.overrideWith(
          (ref) =>
              () => ref.read(authControllerProvider.notifier).sessionExpired(),
        ),
      ],
      child: const NightlifeApp(),
    ),
  );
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
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    supportedLocales: const [Locale('es'), Locale('en')],
  );
}
