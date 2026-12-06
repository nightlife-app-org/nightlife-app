import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'features/events/event_detail_screen.dart';
import 'features/events/tonight_screen.dart';
import 'features/manage/door/door_scanner_screen.dart';
import 'features/manage/manage_screens.dart';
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
        path: '/manage',
        builder: (_, _) => const ManageHomeScreen(),
        routes: [
          GoRoute(
            path: 'venues/:venueId',
            builder: (_, s) =>
                ManageVenueScreen(venueId: s.pathParameters['venueId']!),
            routes: [
              GoRoute(
                path: 'new-event',
                builder: (_, s) =>
                    EventFormScreen(venueId: s.pathParameters['venueId']!),
              ),
              GoRoute(
                path: 'events/:eventId',
                builder: (_, s) => ManageEventScreen(
                  venueId: s.pathParameters['venueId']!,
                  eventId: s.pathParameters['eventId']!,
                ),
                routes: [
                  GoRoute(
                    path: 'door',
                    builder: (_, s) => DoorScannerScreen(
                      eventId: s.pathParameters['eventId']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/auth',
        builder: (_, s) =>
            AuthScreen(register: s.uri.queryParameters['mode'] == 'register'),
      ),
    ],
  );
});
