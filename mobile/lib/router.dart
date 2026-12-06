import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'features/events/event_detail_screen.dart';
import 'features/events/tonight_screen.dart';
import 'features/profile/auth_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/saved/saved_screen.dart';
import 'features/shell/app_shell.dart';
import 'features/tickets/tickets_screen.dart';
import 'features/venues/explore_screen.dart';
import 'features/venues/venue_detail_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  GoRoute tab(String path, Widget Function() screen) => GoRoute(
    path: path,
    pageBuilder: (_, _) => NoTransitionPage(child: screen()),
  );

  return GoRouter(
    initialLocation: '/tonight',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [tab('/tonight', TonightScreen.new)]),
          StatefulShellBranch(routes: [tab('/explore', ExploreScreen.new)]),
          StatefulShellBranch(routes: [tab('/tickets', TicketsScreen.new)]),
          StatefulShellBranch(routes: [tab('/saved', SavedScreen.new)]),
          StatefulShellBranch(routes: [tab('/profile', ProfileScreen.new)]),
        ],
      ),
      // Deep-linkable detail pages, pushed over the tabs.
      GoRoute(
        path: '/events/:id',
        builder: (_, s) => EventDetailScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/venues/:idOrSlug',
        builder: (_, s) =>
            VenueDetailScreen(idOrSlug: s.pathParameters['idOrSlug']!),
      ),
      GoRoute(
        path: '/auth',
        builder: (_, s) =>
            AuthScreen(register: s.uri.queryParameters['mode'] == 'register'),
      ),
    ],
  );
});
